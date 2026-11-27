import "../.."
import Quickshell
import Quickshell.Hyprland
import QtQuick

QtObject {
    id: root

    property string scene: "desktop"
    property string screenName: ""
    property bool spanning: false
    onSpanningChanged: widgetPreview = null
    readonly property string layoutOutput: draftKey(screenName)
    property bool gridEnabled: false
    property bool snapEnabled: true
    property var geometrySource: null
    property var widgetPreview: null
    property var outputDrafts: ({})
    readonly property var draft: draftFor(screenName)
    property var options: ({})
    property var past: []
    property var future: []
    readonly property bool dirty: past.length > 0
    property var gestureStart: null

    function beginGesture() {
        gestureStart = snapshot();
    }

    function finishGesture(canceled) {
        const original = gestureStart;
        gestureStart = null;
        if (!original)
            return;
        if (canceled) {
            restore(original);
        } else if (JSON.stringify(original.layouts) !== JSON.stringify(outputDrafts)
                || JSON.stringify(original.values) !== JSON.stringify(options)) {
            past = past.slice(-79).concat([original]);
            future = [];
        }
    }

    function begin(which, output, span) {
        scene = which;
        widgetPreview = null;
        spanning = which === "desktop" && !!span && Config.desktopSpanWidgets;
        screenName = output || "";
        gestureStart = null;
        outputDrafts = {};
        options = {};
        past = [];
        future = [];
    }

    function draftKey(output, span = spanning) {
        return span && scene === "desktop" ? CanvasLayout.spanningOutput
            : CanvasLayout.sharesLayout(scene) ? "" : output;
    }

    function draftFor(output, span = spanning) {
        const key = draftKey(output, span);
        return outputDrafts[key] || CanvasLayout.layoutFor(scene, key);
    }

    function replace(newDraft, newOptions) {
        if (JSON.stringify(newDraft) === JSON.stringify(draft)
                && JSON.stringify(newOptions) === JSON.stringify(options))
            return;
        if (!gestureStart) {
            past = past.slice(-79).concat([snapshot()]);
            future = [];
        }
        if (newDraft !== draft)
            outputDrafts = Object.assign({}, outputDrafts, { [draftKey(screenName)]: newDraft });
        options = newOptions;
    }

    function update(id, changes) {
        const next = Object.assign({}, draft);
        next[id] = Object.assign({}, next[id] || {}, changes);
        replace(next, options);
    }

    function reset(id) {
        const next = Object.assign({}, draft);
        if (CanvasLayout.definition(id, scene) && next[id]?.visible)
            next[id] = { visible: true, style: next[id].style || "original", options: next[id].options };
        else
            delete next[id];
        replace(next, options);
    }

    function copyWidgets(from) {
        replace(CanvasLayout.withCopiedWidgets(draft, CanvasLayout.layoutFor(from, screenName)), options);
    }

    function setWidgetOption(id, key, value) {
        const options = Object.assign({}, draft[id]?.options || {});
        if (options[key] === value)
            return;
        options[key] = value;
        update(id, { options });
    }

    function moveStripWidget(id, index) {
        const order = SurfaceLayout.order(scene, screenName, draft);
        const oldIndex = order.indexOf(id);
        if (oldIndex < 0 || oldIndex === index || index < 0 || index >= order.length)
            return;
        order.splice(oldIndex, 1);
        order.splice(index, 0, id);
        update("@surface", { order });
    }

    function addWidget(kind, sourceId) {
        const widget = CanvasLayout.definition(kind, scene);
        if (!widget)
            return "";
        const next = Object.assign({}, draft);
        const id = widget.surface && !sourceId ? kind : kind + ":" + Date.now().toString(36) + "-" + Math.random().toString(36).slice(2, 8);
        const source = sourceId ? next[sourceId] || {} : {};
        next[id] = Object.assign({}, source, { visible: true });
        if (SurfaceLayout.isStrip(scene)) {
            const order = SurfaceLayout.order(scene, screenName, draft).filter(key => key !== id);
            next["@surface"] = Object.assign({}, next["@surface"] || {}, { order: order.concat(id) });
            replace(next, options);
            return id;
        }
        const outputArea = spanning && !sourceId ? outputPlacement() : Qt.rect(0, 0, 1, 1);
        const placed = bounds(widget, CanvasLayout.state(scene, id, next, layoutOutput));
        const maxX = Math.min(1 - placed.width, outputArea.x + Math.max(0, outputArea.width - placed.width));
        const maxY = Math.min(1 - placed.height, outputArea.y + Math.max(0, outputArea.height - placed.height));
        const minX = Math.min(maxX, outputArea.x);
        const minY = Math.min(maxY, outputArea.y);
        if (spanning && !sourceId) {
            placed.x = Util.clamp(outputArea.x + widget.x * outputArea.width, minX, maxX);
            placed.y = Util.clamp(outputArea.y + widget.y * outputArea.height, minY, maxY);
            next[id].x = placed.x - widget.x;
            next[id].y = placed.y - widget.y;
        }
        const occupied = [];
        for (const key of Object.keys(draft)) {
            const definition = CanvasLayout.definition(key, scene);
            const state = CanvasLayout.state(scene, key, draft, layoutOutput);
            if (definition && state.visible)
                occupied.push(bounds(definition, state));
        }
        const offsets = [[0, 0], [0, 1], [1, 0], [0, -1], [-1, 0], [1, 1], [-1, 1], [1, -1], [-1, -1]];
        for (const distance of [1, 2, 3]) {
            const spot = offsets.map(([dx, dy]) => ({
                x: Util.clamp(placed.x + dx * distance * (placed.width + 0.016), minX, maxX),
                y: Util.clamp(placed.y + dy * distance * (placed.height + 0.02), minY, maxY)
            })).find(at => occupied.every(other =>
                at.x + placed.width <= other.x || at.x >= other.x + other.width
                || at.y + placed.height <= other.y || at.y >= other.y + other.height));
            if (spot) {
                next[id].x = spot.x - widget.x;
                next[id].y = spot.y - widget.y;
                break;
            }
        }
        replace(next, options);
        return id;
    }

    function outputPlacement() {
        const screen = Quickshell.screens.find(output => output.name === screenName);
        const monitor = screen ? Hyprland.monitorFor(screen) : null;
        const desktop = Wallpaper.desktopBounds;
        if (!monitor || desktop.width <= 0 || desktop.height <= 0)
            return Qt.rect(0, 0, 1, 1);
        return Qt.rect((monitor.x - desktop.x) / desktop.width, (monitor.y - desktop.y) / desktop.height,
            screen.width / desktop.width, screen.height / desktop.height);
    }

    function bounds(widget, state) {
        const size = CanvasLayout.dimensions(widget, state.style);
        const desktop = Wallpaper.desktopBounds;
        const fit = Math.min(desktop.width / 1280, desktop.height / 720);
        const reference = spanning && fit > 0 ? Qt.size(desktop.width / fit, desktop.height / fit)
            : SurfaceLayout.isSurface(scene) ? SurfaceLayout.size(scene) : Qt.size(1280, 720);
        const width = state.fillWidth ? 1 : Math.min(1, size.width * state.scaleX / reference.width);
        const height = state.fillHeight ? 1 : Math.min(1, size.height * state.scaleY / reference.height);
        return { x: Util.clamp(widget.x + state.x, 0, 1 - width), y: Util.clamp(widget.y + state.y, 0, 1 - height), width, height };
    }

    function removeWidget(id) {
        if (!CanvasLayout.definition(id, scene))
            return;
        const next = Object.assign({}, draft);
        if (CanvasLayout.definition(id, scene)?.surface && !id.includes(":"))
            next[id] = Object.assign({}, next[id] || {}, { visible: false });
        else
            delete next[id];
        replace(next, options);
    }

    function change(key, value) {
        if (root.value(key) === value)
            return;
        const next = Object.assign({}, options);
        next[key] = value;
        if (key === "lockBackground" && value === "custom" && !root.value("lockWallpaper"))
            next.lockWallpaper = Wallpaper.current;
        replace(draft, next);
    }

    function changeValues(values) {
        replace(draft, Object.assign({}, options, values));
    }

    function value(key) {
        return options[key] !== undefined ? options[key] : Config[key];
    }

    function snapshot() {
        return { layouts: outputDrafts, values: options, screen: screenName, spanning };
    }

    function restore(state) {
        outputDrafts = state.layouts;
        options = state.values;
        screenName = state.screen;
        spanning = state.spanning;
    }

    function undo() {
        if (gestureStart)
            return;
        if (past.length === 0)
            return;
        const prior = past[past.length - 1];
        future = [Object.assign(snapshot(), { screen: prior.screen, spanning: prior.spanning })].concat(future);
        past = past.slice(0, -1);
        restore(prior);
    }

    function redo() {
        if (gestureStart)
            return;
        if (future.length === 0)
            return;
        const next = future[0];
        past = past.concat([Object.assign(snapshot(), { screen: next.screen, spanning: next.spanning })]);
        future = future.slice(1);
        restore(next);
    }

    function apply(callback) {
        const changes = Object.assign({}, options);
        let layouts = CanvasLayout.layouts;
        for (const output of Object.keys(outputDrafts)) {
            if (JSON.stringify(outputDrafts[output]) !== JSON.stringify(CanvasLayout.layoutFor(scene, output)))
                layouts = CanvasLayout.withLayout(layouts, scene, output, outputDrafts[output]);
        }
        if (layouts !== CanvasLayout.layouts)
            changes.canvasLayouts = JSON.stringify(layouts);
        Config.setEditorValues(changes, callback);
    }
}
