pragma ComponentBehavior: Bound
import "../.."
import "../../vendor/serpantinum" as Serpantinum
import QtQuick

Item {
    id: root

    required property string kind
    property string style: "original"
    property var options: ({})
    property bool catalogPreview: false
    property bool desktopPalette: false
    property string dateText: ""
    property string dayText: ""
    property var player: null
    property bool showMediaDetails: true
    property bool interactive: false
    property bool animating: interactive
    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    signal settingsRequested()
    signal optionSaved(string key, var value)

    readonly property bool needsGpu: kind === "gpu" && visible && !catalogPreview
    property bool gpuSubscribed: false

    function widgetColor(role) {
        return desktopPalette && Wallpaper.spatialPalette ? Theme.targetPalette?.[role] ?? Theme[role] : Theme[role];
    }

    function syncGpuDemand() {
        if (gpuSubscribed !== needsGpu) {
            gpuSubscribed = needsGpu;
            CanvasData.changeDemand("gpu", gpuSubscribed ? 1 : -1);
        }
    }

    onNeedsGpuChanged: syncGpuDemand()
    Component.onCompleted: syncGpuDemand()
    Component.onDestruction: if (gpuSubscribed) CanvasData.changeDemand("gpu", -1)

    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
    readonly property var variant: CanvasLayout.variant(CanvasLayout.definition(kind), style)
    readonly property bool nativeGeometry: !!variant
        && !(softwareRendering && ["resources", "weather", "mediaWidget"].includes(kind))
    readonly property string upstream: nativeGeometry
        ? "../.." + "/vendor/serpantinum/widgets/faces/" + variant[2] : ""
    readonly property bool wantsKeyboardFocus: !!upstreamLoader.item?.wantsKeyboardFocus
    readonly property bool primary: kind === "clockWidget" || kind === "notifications"
    readonly property bool secondary: kind === "dateWidget" || kind === "mediaWidget"
    readonly property color foreground: style === "alternate" ? widgetColor("m3OnSurface") : primary ? widgetColor("m3OnPrimaryContainer")
        : secondary ? widgetColor("m3OnSecondaryContainer")
        : kind === "calendar" ? widgetColor("m3OnSurface") : widgetColor("m3OnTertiaryContainer")
    readonly property color subdued: Qt.tint(foreground, Qt.alpha(tone, 0.16))
    readonly property color tone: style === "alternate" ? widgetColor("m3SurfaceHighest") : primary ? widgetColor("m3PrimaryContainer")
        : secondary ? widgetColor("m3SecondaryContainer")
        : kind === "calendar" ? widgetColor("m3SurfaceHigh") : widgetColor("m3TertiaryContainer")
    readonly property color chipTone: Qt.alpha(foreground, 0.14)
    readonly property var faceLimits: upstreamLoader.item || faceLoader.item
    readonly property var blurBackdrop: faceLimits?.blurBackdrop ?? null
    readonly property var faces: ({
        dateWidget: dateFace, calendar: calendarFace, mediaWidget: mediaFace, weather: weatherFace,
        notifications: notificationFace, resources: resourceFallback
    })

    property bool trackSnowOutline: false

    Loader {
        id: snowPath
        active: root.trackSnowOutline && !root.nativeGeometry
        sourceComponent: Path {
            PathSvg { path: silhouette.pathData }
        }
    }

    function snowOutline() {
        if (!nativeGeometry) {
            const path = snowPath.item;
            if (!path)
                return null;
            return { surface: null, points: Array.from({ length: 48 }, (_, index) => path.pointAtPercent(index / 48)) };
        }

        const backdrop = blurBackdrop;
        const backed = !!backdrop?.visible && backdrop.width > 0 && backdrop.height > 0;
        if (!backed && (kind === "text" || kind === "visualizer" || (kind === "mediaWidget" && style === "simpleLyrics")
                || (kind === "clockWidget" && ["digital", "minimal", "material", "lockscreen", "stretched"].includes(style))))
            return null;

        const surface = backed ? backdrop : faceLimits;
        if (!surface)
            return null;
        const bounds = surface.snowBounds ?? Qt.rect(0, 0, surface.width, surface.height);
        const { x: left, y: top, width, height } = bounds;
        const right = left + width;
        const bottom = top + height;
        if (width <= 0 || height <= 0)
            return null;

        if (!backed && (surface.isRound || style === "circle" || style === "smooth")) {
            const clockDial = kind === "clockWidget";
            const factor = clockDial && style === "lumen" ? 0.435 : clockDial && style === "materialAnalog" ? 0.46 : 0.5;
            const ripple = clockDial && style === "materialAnalog" ? 0.012 : 0;
            const size = Math.min(width, height);
            const points = Array.from({ length: 48 }, (_, index) => {
                const angle = index * Math.PI / 24;
                const radius = size * (factor + ripple * Math.cos(angle * 12));
                return Qt.point(left + width / 2 + radius * Math.sin(angle), top + height / 2 - radius * Math.cos(angle));
            });
            return { surface, points };
        }

        const radius = Math.min(width / 2, height / 2,
            backed ? (backdrop.radius ?? 0) : kind === "image" && style === "rounded" ? Theme.radiusCard : 0);
        if (radius === 0)
            return { surface, points: [Qt.point(left, top), Qt.point(right, top), Qt.point(right, bottom), Qt.point(left, bottom)] };

        const corners = [[right - radius, top + radius], [right - radius, bottom - radius],
            [left + radius, bottom - radius], [left + radius, top + radius]];
        const points = [];
        for (let corner = 0; corner < corners.length; corner++) {
            const [x, y] = corners[corner];
            for (let step = 0; step <= 6; step++) {
                const angle = (corner - 1 + step / 6) * Math.PI / 2;
                points.push(Qt.point(x + radius * Math.cos(angle), y + radius * Math.sin(angle)));
            }
        }
        return { surface, points };
    }

    WidgetSilhouette {
        id: silhouette
        anchors.fill: parent
        visible: !root.nativeGeometry
        kind: root.style === "alternate" ? "calendar" : root.kind
        fill: root.pressed ? Qt.tint(root.tone, Qt.alpha(root.foreground, 0.15))
            : root.hovered ? Qt.tint(root.tone, Qt.alpha(root.foreground, 0.08)) : root.tone
        outline: root.focused ? root.foreground : "transparent"

        Behavior on fill {
            ColorAnimation { duration: Motion.fast }
        }
    }

    component Label: Text {
        color: root.foreground
        font.family: Theme.font
        font.pixelSize: Theme.bodySize
        font.weight: Theme.weightMedium
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Icon: Label {
        font.family: Theme.iconFont
        horizontalAlignment: Text.AlignHCenter
    }

    component Badge: Item {
        property string glyph: ""
        property color fill: root.chipTone
        property color ink: root.foreground
        width: 42
        height: 42

        WidgetSilhouette {
            anchors.fill: parent
            kind: "badge"
            fill: parent.fill
        }

        Icon {
            anchors.fill: parent
            text: parent.glyph
            color: parent.ink
            font.pixelSize: 18
        }
    }

    Loader {
        id: upstreamLoader
        anchors.fill: parent
        source: root.upstream
        enabled: root.interactive
        onLoaded: {
            if (root.kind === "gpu")
                item.gpu = true;
            if ("previewMode" in item)
                item.previewMode = Qt.binding(() => root.catalogPreview);
            if ("isVisVisible" in item)
                item.isVisVisible = Qt.binding(() => visible && root.animating && (!("showBars" in item) || item.showBars));
            if ("player" in item && root.kind === "mediaWidget")
                item.player = Qt.binding(() => root.showMediaDetails ? Serpantinum.MprisController.activePlayer : null);
            if ("continuous" in item && root.kind === "mediaWidget")
                item.continuous = Qt.binding(() => root.style === "wave" || root.options.continuous === true);
            if ("sineWave" in item)
                item.sineWave = Qt.binding(() => root.style !== "smooth" && !root.softwareRendering
                    && root.options.sineWave !== false);
            if ("imagePath" in item)
                item.imagePath = Qt.binding(() => Config.expand(String(root.options.imagePath || "")));
            if ("textContent" in item)
                item.textContent = Qt.binding(() => String(root.options.textContent || ""));
            if ("fontFamily" in item && root.kind === "text")
                item.fontFamily = Qt.binding(() => String(root.options.fontFamily || ""));
            if ("configuredUser" in item)
                item.configuredUser = Qt.binding(() => String(root.options.githubUser || ""));
            if ("noteText" in item)
                item.noteText = Qt.binding(() => String(root.options.noteText || ""));
            if ("noteTitle" in item)
                item.noteTitle = Qt.binding(() => String(root.options.noteTitle || ""));
            for (const option of CanvasLayout.widgetSettings(root.kind, root.style)) {
                if (option.key in item && option.key !== "sineWave" && option.key !== "continuous")
                    item[option.key] = Qt.binding(() => CanvasLayout.optionValue(option, root.options));
            }
        }
    }

    Connections {
        target: upstreamLoader.item
        ignoreUnknownSignals: true
        function onSettingsRequested() { root.settingsRequested(); }
        function onUsernameSaved(username) { root.optionSaved("githubUser", username); }
    }

    Loader {
        id: faceLoader
        anchors.fill: parent
        active: !root.nativeGeometry
        sourceComponent: root.faces[root.kind] || null
    }

    NumberAnimation on opacity {
        id: styleChange
        running: false
        from: 0.55
        to: 1
        duration: Motion.contentIn
        easing.type: Motion.easeOut
    }

    onStyleChanged: styleChange.restart()

    Component {
        id: dateFace

        Item {
            Row {
                x: Theme.spaceSmall
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.gap

                Item {
                    width: 44
                    height: width

                    WidgetSilhouette {
                        anchors.fill: parent
                        kind: "badge"
                        fill: root.chipTone
                    }

                    Label {
                        anchors.fill: parent
                        text: root.dayText
                        font.family: Theme.displayFont
                        font.pixelSize: 28
                        font.weight: Theme.displayWeight
                        font.variableAxes: Theme.displayAxes
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                Label {
                    width: parent.width - 44 - parent.spacing
                    height: 44
                    text: root.dateText
                    font.pixelSize: 15
                }
            }
        }
    }

    Component {
        id: calendarFace

        Calendar {
            anchors.fill: parent
            anchors.margins: Theme.spaceMedium
            stretchRows: true
            enabled: root.interactive
        }
    }

    Component {
        id: mediaFace

        Item {
            id: media

            readonly property bool hasProgress: !!root.player && root.player.positionSupported
                && root.player.lengthSupported && root.player.length > 0
            property int positionTick: 0
            readonly property real progress: {
                const tick = positionTick;
                return hasProgress ? Util.clamp(root.player.position / root.player.length, 0, 1) : -1;
            }

            Timer {
                interval: 1000
                running: media.visible && media.hasProgress && root.player.isPlaying
                repeat: true
                onTriggered: media.positionTick++
            }

            Row {
                x: Theme.spaceMedium
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spaceSmall

                Badge {
                    glyph: !playback.enabled ? "\uf001" : root.player.isPlaying ? "\uf04c" : "\uf04b"
                    fill: playback.enabled ? root.widgetColor("m3Secondary") : root.chipTone
                    ink: playback.enabled ? root.widgetColor("m3OnSecondary") : root.foreground

                    TouchArea {
                        id: playback

                        anchors.fill: parent
                        feedbackRadius: width / 2
                        enabled: root.interactive && !!root.player
                            && (root.player.isPlaying ? root.player.canPause : root.player.canPlay)
                        actionName: enabled ? (root.player.isPlaying ? "Pause" : "Play") : ""
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.player.togglePlaying()
                        onKeyboardActivated: root.player.togglePlaying()
                    }
                }

                Column {
                    width: parent.width - 42 - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Label {
                        width: parent.width
                        text: root.player && root.player.trackTitle ? root.player.trackTitle : "Nothing playing"
                        font.pixelSize: Theme.bodySize + 2
                        font.weight: Theme.weightSemibold
                    }

                    Label {
                        width: parent.width
                        visible: text !== ""
                        text: root.player && root.showMediaDetails ? (root.player.trackArtist || root.player.identity || "") : ""
                        color: root.subdued
                        font.pixelSize: Theme.labelSize
                    }

                    WidgetWave {
                        width: parent.width
                        height: 9
                        ink: root.foreground
                        track: Qt.alpha(root.foreground, media.hasProgress ? 0.22 : 0.45)
                        progress: media.progress
                    }
                }
            }
        }
    }

    Component {
        id: weatherFace

        Item {
            Row {
                x: Theme.spaceMedium
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spaceSmall

                Badge { glyph: CanvasData.weatherIcon }

                Column {
                    width: parent.width - 42 - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        width: parent.width
                        text: CanvasData.temperature === null ? "Weather" : Util.formatTemperature(CanvasData.temperature)
                        font.family: Theme.displayFont
                        font.pixelSize: CanvasData.temperature === null ? 20 : 32
                        font.weight: Theme.displayWeight
                        font.variableAxes: Theme.displayAxes
                    }

                    Label {
                        width: parent.width
                        text: CanvasData.weatherCondition || (CanvasData.weatherLoading ? "Updating forecast…"
                            : CanvasData.weatherError || (CanvasData.coordinates ? "Weather unavailable" : "Set location"))
                        font.pixelSize: Theme.labelSize
                        color: root.subdued
                    }
                }
            }
        }
    }

    Component {
        id: notificationFace

        Item {
            Row {
                x: Theme.spaceMedium
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spaceSmall

                Badge { glyph: "\uf0f3" }

                Column {
                    width: parent.width - 42 - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        width: parent.width
                        text: Notif.unread > 0 ? Notif.unread + " unread" : "All caught up"
                        font.family: Theme.displayFont
                        font.pixelSize: 21
                        minimumPixelSize: 15
                        fontSizeMode: Text.HorizontalFit
                        font.weight: Theme.displayWeight
                        font.variableAxes: Theme.displayAxes
                    }

                    Label {
                        width: parent.width
                        text: "Notifications"
                        font.pixelSize: Theme.labelSize
                        color: root.subdued
                    }
                }
            }
        }
    }

    Component {
        id: resourceFallback

        Item {
            Column {
                x: Theme.spaceMedium
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spaceXSmall

                Row {
                    width: parent.width
                    spacing: Theme.gap

                    Icon {
                        width: 20
                        height: 24
                        text: "\uf080"
                        font.pixelSize: 16
                    }

                    Label {
                        width: parent.width - 20 - parent.spacing
                        height: 24
                        text: CanvasData.memoryUsed < 0 ? "System resources" : "RAM " + CanvasData.memoryUsed + "%"
                        font.family: Theme.displayFont
                        font.pixelSize: 19
                        font.weight: Theme.displayWeight
                        font.variableAxes: Theme.displayAxes
                    }
                }

                WidgetWave {
                    width: parent.width
                    height: 9
                    ink: root.foreground
                    track: root.chipTone
                    progress: CanvasData.memoryUsed / 100
                }

                Label {
                    width: parent.width
                    text: CanvasData.loadAverage ? "Load average  " + CanvasData.loadAverage : "Reading system data…"
                    font.pixelSize: Theme.labelSize
                    color: root.subdued
                }
            }
        }
    }
}
