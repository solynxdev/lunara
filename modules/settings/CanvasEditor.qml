import "../.."
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import Quickshell.Io
import QtQuick.Layouts

Flickable {
    id: root

    required property var editor
    property var outputs: []
    property string section: "objects"
    property string selection: ""
    property bool catalogOpen: false
    signal chosen(string id)

    readonly property bool surface: SurfaceLayout.isSurface(editor.scene)
    readonly property bool strip: SurfaceLayout.isStrip(editor.scene)
    readonly property var surfaceState: CanvasLayout.state(editor.scene, "@surface", editor.draft)
    readonly property bool lock: editor.scene === "lock"
    readonly property bool minimal: lock && editor.value("lockMinimal")
    readonly property var objectState: CanvasLayout.state(editor.scene, selection, editor.draft)
    readonly property var selectedWidget: CanvasLayout.definition(selection, editor.scene)
    readonly property bool stretchable: CanvasLayout.flexible(selectedWidget, objectState.style)
    readonly property int selectedPosition: placedWidgets.findIndex(widget => widget.id === selection)
    readonly property var selectedObject: selectedWidget || CanvasLayout.lockObjects.find(item => item.id === root.selection)
    readonly property bool optional: selectedWidget !== null
    readonly property var geometry: editor.geometrySource?.geometryFor(selection) || null
    readonly property size surfaceBase: strip
        ? SurfaceLayout.stripBaseSize(editor.scene, editor.screenName, editor.draft)
        : SurfaceLayout.size(editor.scene)
    readonly property size surfacePadding: strip ? Qt.size(0, 0)
        : Qt.size(2 * Theme.spaceMedium, Theme.controlHeight + 3 * Theme.gap)
    readonly property var widgetOptions: selectedWidget ? ({
        image: [{ key: "imagePath", label: "Image path", placeholder: "/path/to/image" }],
        text: [{ key: "textContent", label: "Text", placeholder: "Your text" },
               { key: "fontFamily", label: "Font", placeholder: Theme.font }],
        github: [{ key: "githubUser", label: "GitHub username", placeholder: "Username" }],
        notes: [{ key: "noteTitle", label: "Title", placeholder: "Note title" },
                { key: "noteText", label: "Note", placeholder: "Write a note", multiline: true }]
    })[selectedWidget.kind] || [] : []
    readonly property var placedWidgets: {
        if (minimal)
            return [];
        const ids = strip ? SurfaceLayout.order(editor.scene, editor.screenName, editor.draft)
            : CanvasLayout.instanceKey(editor.scene, editor.draft).split("|").filter(id => root.widgetEnabled(id));
        const placed = ids.map(id => CanvasLayout.definition(id, editor.scene));
        const counts = {};
        return placed.map(widget => {
            const n = (counts[widget.kind] || 0) + 1;
            counts[widget.kind] = n;
            return n === 1 ? widget : Object.assign({}, widget, { label: widget.label + " " + n });
        });
    }
    readonly property int controlWidth: Math.min(138, contentWidth * 0.48)

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: Math.max(0, width - Theme.spaceSmall)
    contentHeight: panel.implicitHeight
    Controls.ScrollBar.vertical: EdgeScrollbar {}
    onSectionChanged: {
        contentY = 0;
        catalogOpen = false;
    }
    onPlacedWidgetsChanged: {
        if (editor && optional && !widgetEnabled(selection))
            chosen(lock ? "clock" : "");
    }

    function widgetEnabled(id) {
        return CanvasLayout.state(editor.scene, id, editor.draft).visible;
    }

    function addWidget(id) {
        const instance = editor.addWidget(id);
        if (instance) {
            chosen(instance);
            catalogOpen = false;
        }
    }

    function surfacePixels(axis, scale) {
        return Math.round(surfaceBase[axis] * scale + surfacePadding[axis]);
    }

    function dimensionLimit(axis) {
        const width = axis === "width";
        const nominal = width ? geometry.nominalWidth : geometry.nominalHeight;
        const viewport = width ? geometry.viewportWidth : geometry.viewportHeight;
        return Math.max(Math.round(nominal * 0.55),
            Math.round(Math.min(viewport, nominal * (stretchable ? 64 : 1.65))));
    }

    function setPixels(axis, value) {
        if (!geometry)
            return;
        if (axis === "x" || axis === "y") {
            const horizontal = axis === "x";
            const origin = horizontal ? geometry.originX : geometry.originY;
            const extent = horizontal ? geometry.viewportWidth : geometry.viewportHeight;
            editor.update(selection, { [axis]: (value - origin) / Math.max(1, extent) });
        } else {
            const horizontal = axis === "width";
            const nominal = horizontal ? geometry.nominalWidth : geometry.nominalHeight;
            const key = optional ? (horizontal ? "scaleX" : "scaleY") : "scale";
            editor.update(selection, { [key]: value / Math.max(1, nominal) });
        }
    }

    function findWeatherLocation(automatic) {
        if (locationProcess.running || (!automatic && citySearch.text.trim().length < 2))
            return;
        locationProcess.automatic = automatic;
        locationProcess.query = citySearch.text.trim();
        locationSearch.results = [];
        locationSearch.status = automatic ? "Detecting location…" : "Searching…";
        locationProcess.running = true;
    }

    function chooseWeatherLocation(place) {
        const latitude = Number(place.latitude);
        const longitude = Number(place.longitude);
        const city = place.name || place.city;
        if (!city || !Number.isFinite(latitude) || !Number.isFinite(longitude)
                || Math.abs(latitude) > 90 || Math.abs(longitude) > 180) {
            locationSearch.status = "Location unavailable";
            return;
        }
        Config.setEditorValues({
            weatherLocation: latitude + "," + longitude,
            weatherLabel: city
        });
        locationSearch.results = [];
        locationSearch.status = "";
        citySearch.text = "";
        Qt.callLater(CanvasData.refreshWeather);
    }

    Process {
        id: locationProcess
        property bool automatic: false
        property string query: ""
        command: ["curl", "--fail", "--silent", "--max-time", "6"].concat(automatic
            ? ["https://ipapi.co/json/"]
            : ["--get", "--data-urlencode", "name=" + query, "--data", "count=5",
                "https://geocoding-api.open-meteo.com/v1/search"])
        stdout: StdioCollector { id: locationOutput }

        onExited: (code) => {
            if (code !== 0) {
                locationSearch.status = "Could not look up a location";
                return;
            }
            try {
                const response = JSON.parse(locationOutput.text);
                if (automatic) {
                    root.chooseWeatherLocation(response);
                } else {
                    locationSearch.results = response.results || [];
                    locationSearch.status = locationSearch.results.length ? "" : "No matching cities";
                }
            } catch (error) {
                locationSearch.status = "Could not look up a location";
            }
        }
    }

    FileDialog {
        id: pictureDialog
        property string widgetId: ""
        title: "Choose an image"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.gif *.svg *.avif)"]
        onAccepted: root.editor.setWidgetOption(widgetId, "imagePath", decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")))
    }

    Column {
        id: panel

        width: root.contentWidth
        spacing: Theme.gap

        Column {
            width: parent.width
            spacing: Theme.gap
            visible: root.section === "objects"

            Flow {
                width: parent.width
                spacing: Theme.spaceXSmall
                visible: root.outputs.length > 1

                Repeater {
                    model: root.outputs
                    delegate: CanvasButton {
                        required property var modelData
                        text: modelData.name
                        checked: root.editor.screenName === modelData.name
                        Accessible.name: "Edit widgets on " + modelData.name
                        onClicked: root.editor.screenName = modelData.name
                    }
                }
            }

            Repeater {
                model: root.surface ? ["width", "height"] : []
                delegate: CanvasInspectorSlider {
                    required property string modelData
                    readonly property string key: root.strip ? (modelData === "width" ? "scaleX" : "scaleY") : "scale"
                    title: modelData === "width" ? "Surface width" : "Surface height"
                    low: root.surfacePixels(modelData, 0.65)
                    high: root.surfacePixels(modelData, 1.5)
                    suffix: " px"
                    amount: root.surfacePixels(modelData, root.surfaceState[key])
                    onChanged: (value) => root.editor.update("@surface", {
                        [key]: (value - root.surfacePadding[modelData]) / root.surfaceBase[modelData]
                    })
                }
            }

            Text { width: parent.width; topPadding: Theme.gap; color: Theme.m3OnSurfaceVariant; font.family: Theme.font; font.weight: Theme.weightSemibold; font.pixelSize: Theme.labelSize; text: root.lock ? "Lock elements" : "Widgets" }

            SettingRow {
                width: parent.width
                visible: root.lock
                title: "Minimal layout"
                contentWidth: 46
                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.minimal
                    onToggled: {
                        if (!root.minimal)
                            root.chosen("clock");
                        root.editor.change("lockMinimal", !root.minimal);
                    }
                }
            }

            Repeater {
                model: root.minimal ? CanvasLayout.lockObjects.filter(item => item.id === "clock" || item.id === "date")
                    : root.lock ? CanvasLayout.lockObjects.concat(root.placedWidgets) : root.placedWidgets
                delegate: CanvasButton {
                    required property var modelData
                    width: parent.width
                    glyph: modelData.glyph || ""
                    text: modelData.label
                    checked: root.selection === modelData.id
                    onClicked: root.chosen(modelData.id)
                }
            }

            CanvasButton {
                text: root.catalogOpen ? "Close widget picker" : "Add widget"
                glyph: root.catalogOpen ? "\uf00d" : "\uf067"
                visible: !root.minimal
                checked: root.catalogOpen
                onClicked: root.catalogOpen = !root.catalogOpen
            }

            Item {
                width: parent.width
                height: root.catalogOpen && !root.minimal ? catalog.implicitHeight : 0
                clip: true
                opacity: root.catalogOpen && !root.minimal ? 1 : 0
                enabled: root.catalogOpen && !root.minimal
                Behavior on height { NumberAnimation { duration: Motion.overlay; easing.type: Motion.easeOut } }
                Behavior on opacity { NumberAnimation { duration: Motion.contentIn } }

                Grid {
                    id: catalog
                    width: parent.width
                    columns: 2
                    spacing: Theme.spaceXSmall
                    Repeater {
                        model: CanvasLayout.catalog(root.editor.scene).filter(widget => !widget.surface || !root.widgetEnabled(widget.id))
                        GlassCard {
                            id: tile
                            required property var modelData
                            width: (catalog.width - catalog.spacing) / 2
                            height: 82
                            color: pick.containsMouse ? Theme.glassPanelHover : Theme.glassPanel
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Loader {
                                id: sampleLoader
                                active: root.catalogOpen && !root.minimal && !tile.modelData.surface
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 28 - height / 2
                                readonly property size sample: CanvasLayout.dimensions(CanvasLayout.definition(tile.modelData.id, root.editor.scene), "original")
                                readonly property real fit: Math.min((tile.width - 10) / sample.width, 46 / sample.height)
                                width: sample.width * fit
                                height: sample.height * fit
                                sourceComponent: Item {
                                    WidgetFace {
                                        anchors.centerIn: parent
                                        width: nativeGeometry ? parent.width : sampleLoader.sample.width
                                        height: nativeGeometry ? parent.height : sampleLoader.sample.height
                                        scale: nativeGeometry ? 1 : sampleLoader.fit
                                        kind: tile.modelData.id
                                        catalogPreview: true
                                        dayText: Qt.formatDate(new Date(), "d")
                                        dateText: Qt.formatDate(new Date(), "ddd, MMMM")
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Theme.spaceSmall
                                visible: !!tile.modelData.surface
                                text: tile.modelData.glyph
                                color: Theme.m3Primary
                                font.family: Theme.iconFont
                                font.pixelSize: Theme.titleSize
                            }

                            Text {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Theme.gap
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - Theme.gap
                                text: tile.modelData.label
                                color: Theme.m3OnSurface
                                font.family: Theme.font
                                font.pixelSize: Theme.captionSize
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }

                            TouchArea {
                                id: pick
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                actionName: "Add " + tile.modelData.label
                                onClicked: root.addWidget(tile.modelData.id)
                                onKeyboardActivated: root.addWidget(tile.modelData.id)
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width; topPadding: Theme.gap; color: Theme.m3OnSurfaceVariant; font.family: Theme.font; font.weight: Theme.weightSemibold; font.pixelSize: Theme.labelSize
                text: root.selectedObject ? root.selectedObject.label : ""
                visible: root.selection !== ""
            }

            Text {
                width: parent.width
                text: root.strip ? "Drag left or right to reorder." : "Drag to move, Shift-drag to rotate."
                visible: root.selection !== ""
                font.family: Theme.font
                font.pixelSize: Theme.captionSize
                color: Theme.m3OnSurfaceVariant
                wrapMode: Text.WordWrap
            }

            Flow {
                width: parent.width
                spacing: Theme.spaceXSmall
                visible: root.optional && !root.minimal && variants.count > 1

                Repeater {
                    id: variants
                    model: root.selectedWidget ? CanvasLayout.styles(root.selectedWidget.kind, root.editor.scene) : []
                    delegate: CanvasButton {
                        required property var modelData
                        text: modelData[1]
                        checked: root.objectState.style === modelData[0]
                        onClicked: root.editor.update(root.selection, { style: modelData[0] })
                    }
                }
            }

            Repeater {
                model: root.widgetOptions
                delegate: Column {
                    id: option
                    required property var modelData
                    width: parent.width
                    spacing: Theme.spaceXSmall

                    Text {
                        text: option.modelData.label
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.labelSize
                    }

                    Loader {
                        width: parent.width
                        sourceComponent: option.modelData.multiline ? longInput : shortInput
                    }

                    Component {
                        id: shortInput
                        SurfaceInput {
                            width: parent.width
                            text: String(root.objectState.options[option.modelData.key] || "")
                            placeholderText: option.modelData.placeholder
                            onEditingFinished: root.editor.setWidgetOption(root.selection, option.modelData.key, text.trim())
                        }
                    }

                    Component {
                        id: longInput
                        Controls.TextArea {
                            width: parent.width
                            placeholderText: option.modelData.placeholder
                            text: String(root.objectState.options[option.modelData.key] || "")
                            wrapMode: TextEdit.Wrap
                            color: Theme.m3OnSurface
                            font.family: Theme.font
                            font.pixelSize: Theme.bodySize
                            background: Rectangle { radius: Theme.radiusCard; color: Theme.glassInset }
                            onActiveFocusChanged: {
                                if (!activeFocus && root.selectedWidget?.kind === "notes")
                                    root.editor.setWidgetOption(root.selection, option.modelData.key, text);
                            }
                        }
                    }
                }
            }

            CanvasButton {
                text: "Choose image…"
                visible: root.selectedWidget?.kind === "image"
                onClicked: {
                    pictureDialog.widgetId = root.selection;
                    pictureDialog.open();
                }
            }

            CanvasInspectorSlider {
                visible: root.selectedWidget?.kind === "mediaWidget" && root.objectState.style === "simpleLyrics"
                title: "Lyric lines"
                low: 0
                high: 4
                amount: Number(root.objectState.options.lyricsLines ?? 2)
                onChanged: value => root.editor.setWidgetOption(root.selection, "lyricsLines", value)
            }

            Flow {
                width: parent.width
                spacing: Theme.spaceXSmall
                visible: root.strip && root.selectedPosition >= 0

                CanvasButton {
                    text: "Move left"
                    enabled: root.selectedPosition > 0
                    onClicked: root.editor.moveStripWidget(root.selection, root.selectedPosition - 1)
                }
                CanvasButton {
                    text: "Move right"
                    enabled: root.selectedPosition < root.placedWidgets.length - 1
                    onClicked: root.editor.moveStripWidget(root.selection, root.selectedPosition + 1)
                }
            }

            Flow {
                width: parent.width
                spacing: Theme.spaceXSmall
                visible: root.stretchable

                CanvasButton {
                    text: "Fill width"
                    checked: root.objectState.fillWidth
                    onClicked: root.editor.update(root.selection, checked ? { fillWidth: false } : { fillWidth: true, angle: 0 })
                }
                CanvasButton {
                    text: "Fill height"
                    checked: root.objectState.fillHeight
                    onClicked: root.editor.update(root.selection, checked ? { fillHeight: false } : { fillHeight: true, angle: 0 })
                }
            }

            Repeater {
                model: root.selection === "" || root.strip ? [] : ["x", "y", "width", "height"]
                delegate: CanvasInspectorSlider {
                    required property string modelData
                    readonly property bool position: modelData === "x" || modelData === "y"
                    readonly property bool horizontal: modelData === "x" || modelData === "width"
                    readonly property var box: root.geometry
                    visible: box !== null
                    title: ({ x: "X position", y: "Y position", width: "Width", height: "Height" })[modelData]
                    low: !position && box ? Math.round(0.55 * (horizontal ? box.nominalWidth : box.nominalHeight)) : 0
                    high: !box ? 1 : position ? Math.max(1, Math.round(horizontal
                        ? box.viewportWidth - box.width : box.viewportHeight - box.height)) : root.dimensionLimit(modelData)
                    enabled: position || !(horizontal ? root.objectState.fillWidth : root.objectState.fillHeight)
                    suffix: " px"
                    amount: box ? Math.round(box[modelData]) : 0
                    onChanged: (value) => root.setPixels(modelData, value)
                }
            }

            Repeater {
                model: root.selection === "" || root.strip ? [] : [
                    { key: "angle", label: "Rotation", from: -180, to: 180, suffix: "°" },
                    { key: "layer", label: "Layer", from: -20, to: 20, suffix: "" }
                ]
                delegate: CanvasInspectorSlider {
                    required property var modelData
                    title: modelData.label
                    low: modelData.from
                    high: modelData.to
                    suffix: modelData.suffix
                    amount: root.objectState[modelData.key]
                    onChanged: (value) => root.editor.update(root.selection, { [modelData.key]: value })
                }
            }

            Flow {
                width: parent.width
                spacing: Theme.gap
                visible: root.selection !== ""

                CanvasButton { text: "Reset object"; visible: !root.strip; onClicked: root.editor.reset(root.selection) }
                CanvasButton {
                    text: "Duplicate"
                    visible: !root.strip && root.optional && root.widgetEnabled(root.selection)
                    onClicked: root.chosen(root.editor.addWidget(root.selectedWidget.kind, root.selection))
                }
                CanvasButton {
                    text: "Remove widget"
                    visible: root.optional && root.widgetEnabled(root.selection)
                    onClicked: {
                        root.editor.removeWidget(root.selection);
                        root.chosen(root.lock ? "clock" : "");
                    }
                }
            }

            CanvasButton {
                text: root.lock ? "Copy desktop widgets" : "Copy lock widgets"
                visible: !root.minimal && !root.surface
                enabled: CanvasLayout.instanceKey(root.lock ? "desktop" : "lock", null, root.editor.screenName).split("|")
                    .some(id => CanvasLayout.state(root.lock ? "desktop" : "lock", id, null, root.editor.screenName).visible)
                onClicked: root.editor.copyWidgets(root.lock ? "desktop" : "lock")
            }

            Column {
                id: locationSearch
                width: parent.width
                spacing: Theme.spaceXSmall
                visible: !root.minimal && root.placedWidgets.some(widget => widget.kind === "weather")
                property var results: []
                property string status: ""

                Text {
                    width: parent.width
                    text: Config.weatherLabel || "Weather location"
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    elide: Text.ElideRight
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.spaceXSmall

                    SurfaceInput {
                        id: citySearch
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        placeholderText: "Search for a city"
                        onAccepted: root.findWeatherLocation(false)
                    }
                    CanvasButton {
                        glyph: "\uf002"
                        Accessible.name: "Search for a city"
                        enabled: !locationProcess.running && citySearch.text.trim().length >= 2
                        onClicked: root.findWeatherLocation(false)
                    }
                    CanvasButton {
                        glyph: "\uf05b"
                        Accessible.name: "Auto-detect using your internet connection"
                        enabled: !locationProcess.running
                        onClicked: root.findWeatherLocation(true)
                    }
                }

                Text {
                    visible: text !== ""
                    text: locationSearch.status || (CanvasData.weatherLoading ? "Updating forecast…" : CanvasData.weatherError)
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                }

                Repeater {
                    model: locationSearch.results
                    delegate: CanvasButton {
                        required property var modelData
                        width: locationSearch.width
                        quiet: true
                        text: [modelData.name, modelData.admin1, modelData.country].filter(Boolean).join(", ")
                        onClicked: root.chooseWeatherLocation(modelData)
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Theme.gap
                visible: root.lock

                Text { width: parent.width; topPadding: Theme.gap; color: Theme.m3OnSurfaceVariant; font.family: Theme.font; font.weight: Theme.weightSemibold; font.pixelSize: Theme.labelSize; text: "Default placement" }

                Segmented {
                    width: parent.width
                    options: [
                        { value: "left", label: "Left" }, { value: "center", label: "Centre" },
                        { value: "right", label: "Right" }
                    ]
                    current: root.editor.value("lockAlign")
                    onSelected: (value) => root.editor.change("lockAlign", value)
                }

                Text { width: parent.width; topPadding: Theme.gap; color: Theme.m3OnSurfaceVariant; font.family: Theme.font; font.weight: Theme.weightSemibold; font.pixelSize: Theme.labelSize; text: "Show on lock screen" }

                Repeater {
                    model: [{ label: "Clock seconds", key: "lockShowSeconds" }].concat(root.minimal ? [] : [
                        { label: "Avatar", key: "lockShowAvatar" },
                        { label: "Media controls", key: "lockShowMedia" },
                        { label: "Power buttons", key: "lockShowPower" }
                    ])
                    delegate: SettingRow {
                        required property var modelData
                        width: parent.width
                        title: modelData.label
                        contentWidth: root.controlWidth
                        ToggleSwitch {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            checked: root.editor.value(modelData.key)
                            onToggled: root.editor.change(modelData.key, !checked)
                        }
                    }
                }
            }
        }

        Column {
            width: parent.width
            spacing: Theme.gap
            visible: root.section === "background" && root.lock

            Text { width: parent.width; topPadding: Theme.gap; color: Theme.m3OnSurfaceVariant; font.family: Theme.font; font.weight: Theme.weightSemibold; font.pixelSize: Theme.labelSize; text: "Lock background" }

            Repeater {
                model: [
                    { value: "wallpaper", label: "Follow desktop wallpaper" },
                    { value: "custom", label: "Choose a different image" },
                    { value: "theme", label: "Theme colour" }
                ]
                delegate: CanvasButton {
                    required property var modelData
                    width: parent.width
                    text: modelData.label
                    checked: root.editor.value("lockBackground") === modelData.value
                    onClicked: root.editor.change("lockBackground", modelData.value)
                }
            }

            CanvasInspectorSlider {
                title: "Blur"; low: 0; high: 80; suffix: "%"
                amount: root.editor.value("lockBlur")
                enabled: root.editor.value("lockBackground") !== "theme"
                onChanged: (value) => root.editor.change("lockBlur", value)
            }
            CanvasInspectorSlider {
                title: "Dim"; low: 0; high: 85; suffix: "%"
                amount: root.editor.value("lockDim")
                onChanged: (value) => root.editor.change("lockDim", value)
            }
        }
    }

}
