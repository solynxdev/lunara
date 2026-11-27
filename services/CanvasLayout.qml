pragma Singleton
import Quickshell
import ".."
import QtQuick

Singleton {
    id: root

    readonly property var widgets: [
        { id: "clockWidget", label: "Clock", glyph: "\uf017", x: 0.06, y: 0.12, width: 116, height: 116, defaultStyle: "material", variants: [
            ["digital", "Digital", "clock/ClockFaceDigital.qml", 232, 110],
            ["analog", "Analog", "clock/ClockFaceAnalog.qml", 150, 150],
            ["minimal", "Minimal", "clock/ClockFaceMinimal.qml", 216, 88],
            ["material", "Material", "clock/ClockFaceMaterial.qml", 116, 116],
            ["materialAnalog", "Material Analog", "clock/ClockFaceMaterialAnalog.qml", 148, 148],
            ["lumen", "Lumen", "clock/ClockFaceMaterialLumen.qml", 148, 148],
            ["lockscreen", "Lock Screen", "clock/ClockFaceLockscreen.qml", 252, 226],
            ["stretched", "Stretched", "clock/ClockFaceStretched.qml", 230, 144]
        ] },
        { id: "mediaWidget", label: "Now playing", glyph: "\uf001", x: 0.06, y: 0.64, width: 176, height: 176, defaultStyle: "round", variants: [
            ["full", "Full", "music/MusicFace.qml", 340, 154],
            ["round", "Round", "music/MusicFaceRound.qml", 176, 176],
            ["lyrics", "Lyrics", "music/MusicFaceLyrics.qml", 300, 220],
            ["simpleLyrics", "Simple Lyrics", "music/MusicFaceLyricsSimple.qml", 310, 150],
            ["wave", "Vinyl Wave", "music/MusicFaceRound.qml", 176, 176]
        ] },
        { id: "weather", label: "Weather", glyph: "\uf185", x: 0.76, y: 0.5, width: 116, height: 116, defaultStyle: "round", variants: [
            ["compact", "Compact", "weather/WeatherFaceCompact.qml", 216, 112],
            ["full", "Full", "weather/WeatherFaceFull.qml", 352, 184],
            ["round", "Round", "weather/WeatherFaceRound.qml", 116, 116]
        ] },
        { id: "resources", label: "Memory", glyph: "\uf538", x: 0.76, y: 0.84, width: 108, height: 108, defaultStyle: "circle", variants: [
            ["default", "Card", "usage/RamFace.qml", 210, 110],
            ["circle", "Wavy Ring", "usage/RamFaceCircle.qml", 108, 108],
            ["graph", "Graph", "usage/RamFaceGraph.qml", 270, 142],
            ["smooth", "Smooth Ring", "usage/RamFaceCircle.qml", 108, 108]
        ] },
        { id: "battery", label: "Battery", glyph: "\uf240", x: 0.63, y: 0.84, width: 108, height: 108, defaultStyle: "circle", variants: [
            ["default", "Card", "battery/BatteryFace.qml", 210, 110],
            ["circle", "Wavy Ring", "battery/BatteryFaceCircle.qml", 108, 108],
            ["smooth", "Smooth Ring", "battery/BatteryFaceCircle.qml", 108, 108]
        ] },
        { id: "visualizer", label: "Visualizer", glyph: "\uf080", x: 0.26, y: 0.74, width: 520, height: 155, defaultStyle: "bars", variants: [
            ["bars", "Bars", "visualizer/VisualizerFace.qml", 520, 155],
            ["continuous", "Continuous", "visualizer/VisualizerFaceContinuous.qml", 520, 155]
        ] },
        { id: "cpu", label: "CPU", glyph: "\uf2db", x: 0.67, y: 0.22, width: 108, height: 108, defaultStyle: "circle", variants: [
            ["default", "Card", "usage/CpuFace.qml", 210, 110],
            ["circle", "Wavy Ring", "usage/CpuFaceCircle.qml", 108, 108],
            ["graph", "Graph", "usage/CpuFaceGraph.qml", 270, 142]
        ] },
        { id: "gpu", label: "GPU", glyph: "\uf26c", x: 0.73, y: 0.22, width: 108, height: 108, defaultStyle: "circle", variants: [
            ["default", "Card", "usage/CpuFace.qml", 210, 110],
            ["circle", "Wavy Ring", "usage/CpuFaceCircle.qml", 108, 108],
            ["graph", "Graph", "usage/CpuFaceGraph.qml", 270, 142]
        ] },
        { id: "network", label: "Network", glyph: Util.wifiGlyph, x: 0.73, y: 0.68, width: 198, height: 48, defaultStyle: "pill", variants: [
            ["pill", "Pill", "network/NetworkFace.qml", 198, 48],
            ["text", "Text", "network/NetworkFace.qml", 198, 44]
        ] },
        { id: "temp", label: "Temperature", glyph: "\uf2c9", x: 0.67, y: 0.4, width: 108, height: 108, defaultStyle: "circle", variants: [
            ["default", "Card", "usage/TempFace.qml", 210, 110],
            ["circle", "Wavy Ring", "usage/TempFaceCircle.qml", 108, 108],
            ["graph", "Graph", "usage/TempFaceGraph.qml", 270, 142]
        ] },
        { id: "disk", label: "Disk", glyph: "\uf0a0", x: 0.67, y: 0.58, width: 108, height: 108, defaultStyle: "circle", variants: [
            ["default", "Card", "usage/DiskFace.qml", 210, 110],
            ["circle", "Wavy Ring", "usage/DiskFaceCircle.qml", 108, 108]
        ] },
        { id: "github", label: "GitHub", glyph: "\uf09b", x: 0.4, y: 0.06, width: 540, height: 180, defaultStyle: "default", variants: [
            ["default", "Card", "github/GithubFace.qml", 540, 180]
        ] },
        { id: "image", label: "Image", glyph: "\uf03e", x: 0.37, y: 0.15, width: 300, height: 200, defaultStyle: "rect", variants: [
            ["rect", "Rectangle", "image/ImageFaceRect.qml", 300, 200],
            ["rounded", "Rounded", "image/ImageFaceRounded.qml", 300, 200],
            ["round", "Round", "image/ImageFaceRound.qml", 180, 180]
        ] },
        { id: "user", label: "User", glyph: "\uf007", x: 0.08, y: 0.06, width: 260, height: 140, defaultStyle: "default", variants: [
            ["default", "Card", "user/UserFace.qml", 260, 140]
        ] },
        { id: "notes", label: "Notes", glyph: "\uf249", x: 0.38, y: 0.32, width: 300, height: 280, defaultStyle: "default", variants: [
            ["default", "Card", "notes/NotesFace.qml", 300, 280]
        ] },
        { id: "timer", label: "Timer", glyph: "\uf254", x: 0.38, y: 0.32, width: 360, height: 280, defaultStyle: "timer", variants: [
            ["timer", "Timer", "timer/TimerFaceTimer.qml", 360, 280],
            ["stopwatch", "Stopwatch", "timer/TimerFaceStopwatch.qml", 360, 280],
            ["pomodoro", "Pomodoro", "timer/TimerFacePomodoro.qml", 360, 280]
        ] },
        { id: "text", label: "Text", glyph: "\uf034", x: 0.4, y: 0.3, width: 320, height: 90, defaultStyle: "default", variants: [
            ["default", "Card", "text/TextFace.qml", 320, 90]
        ] },
        { id: "snake", label: "Snake", glyph: "\uf544", x: 0.21, y: 0.32, width: 540, height: 250, defaultStyle: "default", variants: [
            ["default", "Card", "snake/SnakeFace.qml", 540, 250]
        ] },
        { id: "dateWidget", label: "Date", glyph: "\uf133", x: 0.06, y: 0.28, width: 216, height: 64 },
        { id: "calendar", label: "Calendar", glyph: "\uf073", x: 0.76, y: 0.14, width: 256, height: 252 },
        { id: "notifications", label: "Notifications", glyph: "\uf0f3", x: 0.76, y: 0.68, width: 216, height: 78 }
    ]

    readonly property var lockObjects: [
        { id: "avatar", label: "Avatar" },
        { id: "clock", label: "Lock clock" },
        { id: "date", label: "Lock date" },
        { id: "media", label: "Media controls" },
        { id: "power", label: "Power controls" }
    ]

    function catalog(scene) {
        if (!SurfaceLayout.isSurface(scene))
            return widgets;
        const panels = SurfaceLayout.definitions(scene);
        return scene === "dashboard"
            ? panels.concat(widgets.filter(widget => ["weather", "resources", "gpu", "network", "visualizer", "text", "image"].includes(widget.id)))
            : panels;
    }

    function definition(id, scene) {
        const kind = String(id || "").split(":")[0];
        const widget = catalog(scene).find(entry => entry.id === kind);
        return widget ? Object.assign({}, widget, { id, kind }) : null;
    }

    function instanceKey(scene, draft, screenName) {
        const layout = draft || layoutFor(scene, screenName);
        return catalog(scene).map(widget => widget.id).concat(Object.keys(layout).filter(id =>
            /^[a-zA-Z]+:[a-zA-Z0-9-]+$/.test(id) && definition(id, scene))).join("|");
    }

    function styles(kind, scene) {
        const widget = definition(kind, scene);
        if (widget?.surface)
            return [["original", "Default"]];
        return widget?.variants || [["original", "Expressive"], ["alternate", "Tonal card"]];
    }

    function variant(widget, style) {
        if (!widget?.variants)
            return null;
        const alternate = { clockWidget: "minimal", mediaWidget: "wave", weather: "compact", resources: "smooth", battery: "smooth" };
        const key = style === "alternate" ? alternate[widget.kind] : style;
        return widget.variants.find(entry => entry[0] === key)
            || widget.variants.find(entry => entry[0] === widget.defaultStyle);
    }

    function dimensions(widget, style) {
        const face = variant(widget, style);
        return face ? Qt.size(face[3], face[4]) : Qt.size(widget.width, widget.height);
    }

    readonly property var lyricAlignments: [
        { value: "left", label: "Left" }, { value: "center", label: "Center" }, { value: "right", label: "Right" }
    ]
    readonly property var graphRates: [6, 10, 12, 15, 20, 30, 60]

    function widgetSettings(kind, style) {
        if (kind === "mediaWidget" && (style === "lyrics" || style === "simpleLyrics")) {
            const controls = [{ key: "lyricsAlignment", label: "Lyric alignment", choices: lyricAlignments, fallback: "left" }];
            if (style === "simpleLyrics") {
                controls.push({ key: "lyricsLines", label: "Lyric lines", low: 0, high: 4, fallback: 2 });
                controls.push({ key: "hideText", label: "Hide text when lyrics are unavailable", toggle: true, fallback: false });
            }
            return controls;
        }
        if (kind === "mediaWidget" && style === "round")
            return [{ key: "continuous", label: "Continuous visualizer", toggle: true, fallback: false }];
        if (["cpu", "gpu", "resources", "temp", "disk", "battery"].includes(kind) && ["circle", "smooth"].includes(style)) {
            const controls = [];
            if (style === "circle")
                controls.push({ key: "sineWave", label: "Wavy ring", toggle: true, fallback: true });
            controls.push({ key: "lineThickness", label: "Ring thickness", low: 3, high: 16,
                step: 0.5, decimals: 1, suffix: " px", fallback: 8 });
            return controls;
        }
        if (["cpu", "gpu", "resources", "temp"].includes(kind) && style === "graph")
            return [{ key: "updatesPerMinute", label: "Graph updates per minute", choices: graphRates.map(rate => ({
                value: rate, label: String(rate)
            })), fallback: 30 }];
        if (kind === "network")
            return [
                { key: "showIcon", label: "Show network icon", toggle: true, fallback: true },
                { key: "showName", label: "Show network name", toggle: true, fallback: true }
            ];
        if (kind === "snake") {
            return [
                { key: "snakeLength", label: "Snake length", low: 16, high: 96, step: 4, fallback: 48 },
                { key: "snakeSpeed", label: "Snake speed", low: 0.25, high: 3, step: 0.25, decimals: 2, suffix: "×", fallback: 1 }
            ];
        }
        return [];
    }

    function optionValue(option, options) {
        const value = options[option.key];
        if (option.toggle)
            return typeof value === "boolean" ? value : option.fallback;
        if (option.choices)
            return option.choices.some(choice => choice.value === value) ? value : option.fallback;
        return Number.isFinite(value) ? Util.clamp(value, option.low, option.high) : option.fallback;
    }

    function flexible(widget, style) {
        return widget?.kind === "visualizer" || widget?.kind === "snake"
            || (widget?.kind === "image" && style !== "round");
    }

    function snapAxis(position, extent, limit, targets, grid, enabled) {
        const maximum = Math.max(0, limit - extent);
        const raw = Util.clamp(position, 0, maximum);
        if (!enabled)
            return { position: raw, guide: -1 };
        if (grid > 0) {
            const snapped = Util.clamp(Math.round(raw / grid) * grid, 0, maximum);
            return { position: snapped, guide: snapped };
        }
        let best = { position: raw, guide: -1 };
        let distance = 10;
        for (const line of [0, limit / 2, limit, ...targets]) {
            for (const offset of [0, extent / 2, extent]) {
                const candidate = line - offset;
                const gap = Math.abs(candidate - raw);
                if (candidate >= 0 && candidate <= maximum && gap < distance) {
                    distance = gap;
                    best = { position: candidate, guide: line };
                }
            }
        }
        return best;
    }

    function resizeSize(start, delta, edges, limits) {
        const fixX = edges.x === 0;
        const fixY = edges.y === 0;
        let w = fixX ? start.width : Util.clamp(start.width + edges.x * delta.x, limits.minW, limits.maxW);
        let h = fixY ? start.height : Util.clamp(start.height + edges.y * delta.y, limits.minH, limits.maxH);
        if (fixY) {
            const low = Math.max(limits.minW, h * limits.minAspect);
            const high = Math.min(limits.maxW, h * limits.maxAspect);
            if (low <= high)
                w = Util.clamp(w, low, high);
        } else if (fixX) {
            const low = Math.max(limits.minH, w / limits.maxAspect);
            const high = Math.min(limits.maxH, w / limits.minAspect);
            if (low <= high)
                h = Util.clamp(h, low, high);
        } else {
            const ratio = w / Math.max(1, h);
            const aspect = Util.clamp(ratio, limits.minAspect, limits.maxAspect);
            if (aspect > 0 && aspect !== ratio) {
                const low = Math.max(limits.minH, limits.minW / aspect);
                const high = Math.min(limits.maxH, limits.maxW / aspect);
                if (low <= high) {
                    h = Util.clamp((w * aspect + h) / (aspect * aspect + 1), low, high);
                    w = h * aspect;
                }
            }
        }
        return Qt.size(w, h);
    }

    readonly property var layouts: {
        try {
            const data = JSON.parse(Config.canvasLayouts);
            return data && typeof data === "object" && !Array.isArray(data) ? data : {};
        } catch (error) {
            return {};
        }
    }

    readonly property string spanningOutput: "@all"

    function sharesLayout(scene) {
        return Config.shareSurfaceLayouts && SurfaceLayout.isSurface(scene);
    }

    function layoutFor(scene, screenName) {
        if (scene === "desktop" && screenName === spanningOutput)
            return layouts.spanning || {};
        const output = screenName ? layouts.outputs?.[screenName] : null;
        const source = sharesLayout(scene) ? layouts.sharedSurfaces : output;
        const layout = source?.[scene] || layouts[scene] || {};
        return scene === "dashboard" ? SurfaceLayout.splitDashboardCalendar(layout) : layout;
    }

    function setSharedSurfaces(enabled, sourceScreen) {
        if (enabled === Config.shareSurfaceLayouts)
            return;
        const values = { shareSurfaceLayouts: enabled };
        if (enabled) {
            const shared = Object.assign({}, layouts.sharedSurfaces);
            for (const scene of Object.keys(SurfaceLayout.names)) {
                if (shared[scene] === undefined)
                    shared[scene] = layoutFor(scene, sourceScreen);
            }
            values.canvasLayouts = JSON.stringify(Object.assign({}, layouts, { sharedSurfaces: shared }));
        }
        Config.setEditorValues(values);
    }

    function withLayout(data, scene, screenName, layout) {
        const next = Object.assign({}, data);
        if (scene === "desktop" && screenName === spanningOutput) {
            next.spanning = layout;
            return next;
        }
        if (scene === "dashboard") {
            layout = Object.assign({}, layout, {
                "@surface": Object.assign({}, layout["@surface"], { clockCalendarSplit: true })
            });
        }
        if (sharesLayout(scene)) {
            next.sharedSurfaces = Object.assign({}, data.sharedSurfaces, { [scene]: layout });
            return next;
        }
        if (!screenName) {
            next[scene] = layout;
            return next;
        }
        const outputs = Object.assign({}, data.outputs || {});
        const output = Object.assign({}, outputs[screenName] || {});
        output[scene] = layout;
        outputs[screenName] = output;
        next.outputs = outputs;
        return next;
    }

    function state(scene, id, draft, screenName) {
        const layout = draft || layoutFor(scene, screenName);
        const value = layout[id] || {};
        const widget = definition(id, scene);
        const style = variant(widget, value.style)?.[0] || (value.style === "alternate" ? "alternate" : "original");
        const stretchable = flexible(widget, style);
        const scaleLimit = stretchable ? 64 : 1.65;
        const scale = Number.isFinite(value.scale) ? Util.clamp(value.scale, 0.55, 1.65) : 1;
        return {
            x: Number.isFinite(value.x) ? Util.clamp(value.x, -1, 1) : 0,
            y: Number.isFinite(value.y) ? Util.clamp(value.y, -1, 1) : 0,
            scale,
            scaleX: Number.isFinite(value.scaleX) ? Util.clamp(value.scaleX, 0.55, scaleLimit) : scale,
            scaleY: Number.isFinite(value.scaleY) ? Util.clamp(value.scaleY, 0.55, scaleLimit) : scale,
            fillWidth: stretchable && value.fillWidth === true,
            fillHeight: stretchable && value.fillHeight === true,
            style,
            options: value.options || {},
            opacity: Number.isFinite(value.opacity) ? Util.clamp(value.opacity, 0, 1) : 1,
            angle: Number.isFinite(value.angle) ? Util.clamp(value.angle, -180, 180) : 0,
            layer: Number.isFinite(value.layer) ? Util.clamp(value.layer, -20, 20) : 0,
            visible: typeof value.visible === "boolean" ? value.visible : screenName !== spanningOutput && !!widget?.defaultVisible && id === widget.kind
        };
    }

    function set(scene, id, changes, screenName) {
        const layout = Object.assign({}, layoutFor(scene, screenName));
        layout[id] = Object.assign({}, layout[id] || {}, changes);
        Config.setValue("canvasLayouts", JSON.stringify(withLayout(layouts, scene, screenName, layout)));
    }

    function withCopiedWidgets(target, source) {
        const next = Object.assign({}, target);
        for (const id of Object.keys(next)) {
            if (definition(id))
                delete next[id];
        }
        for (const id of Object.keys(source)) {
            if (definition(id))
                next[id] = Object.assign({}, source[id]);
        }
        return next;
    }
}
