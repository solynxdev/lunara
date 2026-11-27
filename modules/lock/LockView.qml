import Quickshell
import Quickshell.Services.Mpris
import "../.."
import QtQuick
import QtQuick.Effects
import QtQuick.Controls as Controls
import QtQuick.Layouts

// The lock screen: wallpaper, a scrim, and individually positioned objects. It is
// instantiated once per monitor by LockSurface, and once at preview size by
// Settings, so nothing here may assume it owns the session.
//
// `interactive` is false in the Settings preview: the field never takes focus
// and the power controls cannot run, but every element still renders so the
// preview reflects the toggles it sits next to.
//
// Motion mirrors the reference lock screens: the surface is already opaque
// when the compositor maps it, so the intro is a short per-element settle
// instead of a group fade; typing pulls the identity block back; a successful
// unlock fades the content while the surface is held for one beat.
Item {
    id: root

    property bool interactive: true
    property bool editing: false
    property var editor: null
    property string screenName: ""
    property real widgetRenderScale: 1
    property string selection: ""
    signal chosen(string id)

    property point snapGuide: Qt.point(-1, -1)

    Binding {
        target: root.editor
        property: "geometrySource"
        when: root.editing && root.editor !== null
        value: root
    }

    function geometryFor(id) {
        const handle = [avatarHandle, clockHandle, dateHandle, mediaHandle, powerHandle].find(item => item.objectId === id);
        if (handle) {
            const widget = handle.parent;
            return {
                x: widget.x, y: widget.y,
                width: widget.width * widget.scale, height: widget.height * widget.scale,
                originX: handle.layoutOrigin.x, originY: handle.layoutOrigin.y,
                nominalWidth: widget.width, nominalHeight: widget.height,
                viewportWidth: width, viewportHeight: height
            };
        }
        return widgetLayer.item?.geometryFor(id, 1 / root.widgetRenderScale) || null;
    }

    function alignmentTargets(except) {
        const targets = { x: [], y: [] };
        for (const handle of [avatarHandle, clockHandle, dateHandle, mediaHandle, powerHandle]) {
            const widget = handle.parent;
            if (handle.objectId === except || !widget.visible)
                continue;
            targets.x.push(widget.x, widget.x + widget.width / 2, widget.x + widget.width);
            targets.y.push(widget.y, widget.y + widget.height / 2, widget.y + widget.height);
        }
        return targets;
    }

    function option(key) { return editor ? editor.value(key) : Config[key]; }

    readonly property bool minimal: option("lockMinimal")
    readonly property bool bottomEdge: Config.barPosition === "bottom"
    readonly property bool attached: Config.barFloating
    readonly property real lockIslandInset: attached ? 0 : Config.barMargin
    readonly property bool showAvatar: !minimal && option("lockShowAvatar")
    readonly property bool showPower: !minimal && option("lockShowPower")
    readonly property bool themeBackdrop: option("lockBackground") === "theme"
    readonly property string wallpaperSource: option("lockBackground") === "custom" && option("lockWallpaper")
        ? Wallpaper.stillUrl(option("lockWallpaper")) : Wallpaper.currentUrl

    readonly property var player: {
        const list = Mpris.players.values || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }
    readonly property bool showMedia: !minimal && root.option("lockShowMedia") && (root.player !== null || root.editing)

    readonly property int avatarSize: Math.round(Math.max(52, Math.min(76, root.height * 0.074)))
    readonly property int clockSize: Math.round(Math.max(52, Math.min(124, root.height * 0.125)))
    readonly property int contentWidth: Math.round(Math.min(430, Math.max(260, root.width * 0.42)))
    readonly property int controlWidth: Math.min(root.contentWidth, 380)
    readonly property int fieldHeight: Math.round(Math.max(42, Math.min(50, root.height * 0.046)))
    property real alignment: root.option("lockAlign") === "left" ? 0 : root.option("lockAlign") === "right" ? 1 : 0.5
    Behavior on alignment {
        NumberAnimation { duration: Motion.slower; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.quickOut }
    }

    function naturalX(object) {
        const bandWidth = Math.min(root.width, root.contentWidth);
        const inset = Math.min(root.width * 0.08, (root.width - bandWidth) / 2);
        const origin = inset + (root.width - bandWidth - 2 * inset) * root.alignment;
        return origin + (bandWidth - object.width) * root.alignment;
    }

    function positionX(object, handle) {
        return Util.clamp(naturalX(object) + handle.model.x * root.width + handle.offsetX,
            0, Math.max(0, root.width - object.width));
    }

    function positionY(object, handle, natural) {
        return Util.clamp(natural + handle.model.y * root.height + handle.offsetY,
            0, Math.max(0, root.height - object.height));
    }

    readonly property real avatarBand: root.showAvatar ? root.avatarSize + Theme.spaceMedium : 0
    readonly property real mediaTop: avatarBand + clockEl.height + dateEl.height + Theme.spaceLarge
    readonly property real powerTop: mediaTop + (root.showMedia ? mediaEl.height + Theme.spaceMedium : 0)
    readonly property real objectsTop: Math.max(Theme.spaceMedium,
        (height - (minimal ? clockEl.height + dateEl.height : powerTop + (showPower ? powerEl.height : 0))) / 2)
    readonly property string initials: {
        const name = String(Lock.userName || "").trim();
        if (name.length === 0)
            return "?";
        const parts = name.split(/[\s._-]+/).filter((part) => part.length > 0);
        if (parts.length >= 2)
            return (parts[0].charAt(0) + parts[1].charAt(0)).toUpperCase();
        return String(name.slice(0, 2)).toUpperCase();
    }

    readonly property bool leaving: root.interactive && Lock.unlocking
    readonly property bool actionable: root.interactive && !Lock.unlocking
    // Recede only while something is actually typed, not merely focused: the
    // field takes focus automatically when the lock appears.
    readonly property bool typing: root.actionable && input.activeFocus
        && Lock.password.length > 0
    readonly property bool capsHint: root.interactive && Lock.capsLock

    property real entry: 1

    Component.onCompleted: {
        if (interactive)
            backdropArrival.start();
    }

    NumberAnimation {
        id: backdropArrival
        target: root
        property: "entry"
        from: 0
        to: 1
        duration: Motion.lockClockIn
        easing.type: Easing.OutCubic
    }

    property date now: new Date()
    property string pendingPower: ""

    function runPower(action) {
        pendingPower = "";
        const command = action === "shutdown" ? "poweroff" : action;
        const label = ({ poweroff: "shut down", reboot: "restart", suspend: "suspend" })[command];
        Ui.runSessionAction(label, ["systemctl", command], false);
    }

    Timer { id: powerConfirmation; interval: 4000; onTriggered: root.pendingPower = "" }

    // Seconds countdown for the rate limit, recomputed from the reactive tick.
    readonly property int cooldownLeft: {
        const tick = Lock.cooldownTick;
        return Math.max(0, Math.ceil((Lock.cooldownUntil - Date.now()) / 1000));
    }

    function messageText() {
        if (!root.interactive)
            return "Password";
        if (root.leaving)
            return "Unlocked";
        if (Lock.cooling)
            return "Try again in " + root.cooldownLeft + "s";
        if (Lock.busy)
            return "Checking…";
        if (Lock.failed)
            return Lock.message !== "" ? Lock.message : "Incorrect password. Try again.";
        if (Ui.sessionError && !Lock.password.length)
            return Ui.sessionError;
        if (root.capsHint)
            return "Caps Lock is on";
        return "Password";
    }

    // A revealed element: opacity and a small vertical offset that never
    // touches the Column's layout. The intro timeline below flips `shown`.

    Rectangle {
        anchors.fill: parent
        color: Theme.base
    }

    Image {
        id: backdrop
        anchors.fill: parent
        source: root.themeBackdrop ? "" : root.wallpaperSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        visible: !root.themeBackdrop
        opacity: root.entry
        scale: 1 + (1 - root.entry) * 0.025
    }

    MultiEffect {
        anchors.fill: parent
        source: backdrop
        visible: backdrop.visible && root.option("lockBlur") > 0
        opacity: root.entry
        blurEnabled: true
        blur: Math.max(0.02, root.option("lockBlur") / 100)
        blurMax: 64
        autoPaddingEnabled: false
    }

    // The theme backdrop gets a soft vertical shift instead of a flat plate so
    // the surface still reads as depth rather than a missing image.
    Rectangle {
        anchors.fill: parent
        visible: root.themeBackdrop
        opacity: root.entry
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Theme.mantle.r, Theme.mantle.g, Theme.mantle.b, 0.55) }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.65) }
        }
    }

    // The smoke lifts a little on the way out, so the compositor's reveal is
    // the last step of one continuous brightening rather than a hard cut.
    Rectangle {
        anchors.fill: parent
        color: Theme.base
        opacity: root.leaving ? (root.option("lockDim") / 100) * 0.5 : root.option("lockDim") / 100

        Behavior on opacity {
            NumberAnimation { duration: Motion.lockExit; easing.type: Motion.easeInOut }
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.22) }
            GradientStop { position: 0.34; color: "transparent" }
            GradientStop { position: 0.72; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.3) }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.editing
        sourceComponent: EditorGrid {
            showGrid: !!root.editor?.gridEnabled
            guide: root.snapGuide
        }
    }

    Loader {
        id: widgetLayer
        width: parent.width * root.widgetRenderScale
        height: parent.height * root.widgetRenderScale
        scale: 1 / root.widgetRenderScale
        transformOrigin: Item.TopLeft
        active: !root.minimal
        z: root.editing && CanvasLayout.definition(root.selection) ? 2 : 0
        sourceComponent: WidgetCanvas {
            anchors.fill: parent
            scene: "lock"
            screenName: root.screenName
            editing: root.editing
            selection: root.selection
            editor: root.editor
            opacity: root.leaving ? 0 : root.typing ? Motion.lockRecedeOpacity : 1
            Behavior on opacity { NumberAnimation { duration: Motion.lockFocus; easing.type: Motion.easeOut } }
            onChosen: (id) => root.chosen(id)
        }
    }

    Item {
        id: content

        anchors.fill: parent
        z: 1

        opacity: root.leaving ? 0 : 1
        scale: root.leaving ? Motion.lockLeaveScale : 1
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation { duration: Motion.lockExit; easing.type: Motion.easeInOut }
        }
        Behavior on scale {
            NumberAnimation { duration: Motion.lockExit; easing.type: Motion.easeInOut }
        }

        transform: Translate {
            y: root.leaving ? -Motion.lockRise : 0

            Behavior on y {
                NumberAnimation { duration: Motion.lockExit; easing.type: Motion.easeInOut }
            }
        }

        Component.onCompleted: intro.restart()

        // One timeline, six overlapping settles. Each element owns its own
        // duration, so the clock can take longer than the avatar without
        // delaying the password field behind it.
        SequentialAnimation {
            id: intro

            PauseAnimation { duration: Motion.press }
            ScriptAction { script: avatarEl.shown = true }
            PauseAnimation { duration: Motion.lockStagger }
            ScriptAction { script: clockEl.shown = true }
            PauseAnimation { duration: Motion.lockStagger }
            ScriptAction { script: dateEl.shown = true }
            PauseAnimation { duration: Motion.lockStagger }
            ScriptAction { script: mediaEl.shown = true }
            PauseAnimation { duration: Motion.lockStagger }
            ScriptAction { script: powerEl.shown = true }
        }

        Item {
            id: avatarEl

            width: root.avatarSize
            x: root.positionX(avatarEl, avatarHandle)
            y: root.positionY(avatarEl, avatarHandle, root.objectsTop + (0))
            scale: (avatarHandle.model.scale + avatarHandle.scaleOffset) * (root.typing ? Motion.lockRecedeScale : 1)
            rotation: avatarHandle.model.angle + avatarHandle.angleOffset
            z: root.editing && avatarHandle.selected ? 90 : avatarHandle.model.layer

            height: root.option("lockShowAvatar") ? root.avatarSize : 0
            opacity: avatarEl.shown ? (root.typing ? Motion.lockRecedeOpacity : 1) : 0
            visible: root.showAvatar
            transform: [
                LockStretch {
                    subject: avatarEl
                    id: avatarLift

                    rise: avatarEl.shown ? 0 : Motion.lockRise

                    Behavior on rise {
                        NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
                    }
                },
                DragWobble {
                    subject: avatarEl
                    sample: Qt.point(avatarEl.x, avatarEl.y)
                    dragging: avatarHandle.moving
                    grab: avatarHandle.grabPoint
                }
            ]
            property bool shown: false

            Behavior on opacity {
                NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
            }

            Rectangle {
                width: root.avatarSize
                height: root.avatarSize
                anchors.centerIn: parent
                radius: width / 2
                color: Theme.glassPanel
                border.width: 1
                border.color: Theme.glassBorder

                Text {
                    anchors.centerIn: parent
                    text: root.initials
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Math.round(root.avatarSize * 0.36)
                    font.weight: Font.Medium
                    font.letterSpacing: 1
                }
            }

            CanvasHandle {
                id: avatarHandle
                anchors.fill: parent
                z: 2
                visible: root.editing
                enabled: visible
                scene: "lock"
                screenName: root.screenName
                objectId: "avatar"
                layoutOrigin: Qt.point(root.naturalX(avatarEl), root.objectsTop)
                canvas: root
                editor: root.editor
                selected: root.selection === objectId
                onChosen: (id) => root.chosen(id)
            }
        }

        Text {
            id: clockEl

            width: Math.min(root.width, implicitWidth)
            x: root.positionX(clockEl, clockHandle)
            y: root.positionY(clockEl, clockHandle, root.objectsTop + (root.avatarBand))
            scale: (clockHandle.model.scale + clockHandle.scaleOffset) * (root.typing ? Motion.lockRecedeScale : 1)
            rotation: clockHandle.model.angle + clockHandle.angleOffset
            z: root.editing && clockHandle.selected ? 90 : clockHandle.model.layer

            text: Qt.formatTime(root.now, Config.clock24Hour
                ? (root.option("lockShowSeconds") ? "HH:mm:ss" : "HH:mm")
                : (root.option("lockShowSeconds") ? "h:mm:ss AP" : "h:mm AP"))
            color: Theme.m3OnSurface
            font.family: Theme.displayFont
            font.pixelSize: root.clockSize
            font.weight: Theme.displayWeight
            font.variableAxes: Theme.displayAxes
            textFormat: Text.PlainText
            opacity: clockEl.shown ? (root.typing ? Motion.lockRecedeOpacity : 1) : 0
            transform: [
                LockStretch {
                    subject: clockEl
                    id: clockLift

                    rise: clockEl.shown ? 0 : Motion.lockRise

                    Behavior on rise {
                        NumberAnimation { duration: Motion.lockClockIn; easing.type: Motion.easeOut }
                    }
                },
                DragWobble {
                    subject: clockEl
                    sample: Qt.point(clockEl.x, clockEl.y)
                    dragging: clockHandle.moving
                    grab: clockHandle.grabPoint
                }
            ]
            property bool shown: false

            Behavior on opacity {
                NumberAnimation { duration: Motion.lockClockIn; easing.type: Motion.easeOut }
            }

            CanvasHandle {
                id: clockHandle
                anchors.fill: parent
                z: 2
                visible: root.editing
                enabled: visible
                scene: "lock"
                screenName: root.screenName
                objectId: "clock"
                layoutOrigin: Qt.point(root.naturalX(clockEl), root.objectsTop + root.avatarBand)
                canvas: root
                editor: root.editor
                selected: root.selection === objectId
                onChosen: (id) => root.chosen(id)
            }
        }

        Text {
            id: dateEl

            width: Math.min(root.width, implicitWidth)
            x: root.positionX(dateEl, dateHandle)
            y: root.positionY(dateEl, dateHandle, root.objectsTop + (root.avatarBand + clockEl.height))
            scale: (dateHandle.model.scale + dateHandle.scaleOffset) * (root.typing ? Motion.lockRecedeScale : 1)
            rotation: dateHandle.model.angle + dateHandle.angleOffset
            z: root.editing && dateHandle.selected ? 90 : dateHandle.model.layer

            text: Qt.formatDate(root.now, "dddd d MMMM")
            color: Theme.m3OnSurfaceVariant
            font.family: Theme.font
            font.pixelSize: Theme.labelSize
            font.letterSpacing: 1.2
            opacity: dateEl.shown ? (root.typing ? Motion.lockRecedeOpacity : 1) : 0
            transform: [
                LockStretch {
                    subject: dateEl
                    id: dateLift

                    rise: dateEl.shown ? 0 : Motion.lockRise

                    Behavior on rise {
                        NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
                    }
                },
                DragWobble {
                    subject: dateEl
                    sample: Qt.point(dateEl.x, dateEl.y)
                    dragging: dateHandle.moving
                    grab: dateHandle.grabPoint
                }
            ]
            property bool shown: false

            Behavior on opacity {
                NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
            }

            CanvasHandle {
                id: dateHandle
                anchors.fill: parent
                z: 2
                visible: root.editing
                enabled: visible
                scene: "lock"
                screenName: root.screenName
                objectId: "date"
                layoutOrigin: Qt.point(root.naturalX(dateEl), root.objectsTop + root.avatarBand + clockEl.height)
                canvas: root
                editor: root.editor
                selected: root.selection === objectId
                onChosen: (id) => root.chosen(id)
            }
        }

        Item {
            id: mediaEl

            width: Math.min(root.width, root.controlWidth)
            x: root.positionX(mediaEl, mediaHandle)
            y: root.positionY(mediaEl, mediaHandle, root.objectsTop + (root.mediaTop))
            scale: (mediaHandle.model.scale + mediaHandle.scaleOffset)
            rotation: mediaHandle.model.angle + mediaHandle.angleOffset
            z: root.editing && mediaHandle.selected ? 90 : mediaHandle.model.layer

            height: root.showMedia ? 56 : 0
            visible: root.showMedia
            opacity: mediaEl.shown ? 1 : 0
            transform: [
                LockStretch {
                    subject: mediaEl
                    id: mediaLift

                    rise: mediaEl.shown ? 0 : Motion.lockRise

                    Behavior on rise {
                        NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
                    }
                },
                DragWobble {
                    subject: mediaEl
                    sample: Qt.point(mediaEl.x, mediaEl.y)
                    dragging: mediaHandle.moving
                    grab: mediaHandle.grabPoint
                }
            ]
            property bool shown: false

            Behavior on opacity {
                NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut }
            }

            // A track change pops the note glyph; nothing re-lays out.
            Connections {
                target: root.player

                function onTrackTitleChanged() { mediaPop.restart(); }
                function onIdentityChanged() { mediaPop.restart(); }
                function onIsPlayingChanged() { mediaPop.restart(); }
            }

            SequentialAnimation {
                id: mediaPop

                NumberAnimation {
                    target: mediaGlyph
                    property: "scale"
                    to: Motion.lockPopScale
                    duration: Motion.instant
                    easing.type: Motion.easeOut
                }
                NumberAnimation {
                    target: mediaGlyph
                    property: "scale"
                    to: 1
                    duration: Motion.fast
                    easing.type: Motion.easeOut
                }
            }

            GlassCard {
                anchors.fill: parent
                elevated: true
                radius: Theme.radiusCard

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Theme.spaceSmall
                        rightMargin: Theme.spaceSmall
                    }
                    spacing: Theme.gap

                    Text {
                        id: mediaGlyph

                        Layout.alignment: Qt.AlignVCenter
                        text: "\uf001"
                        color: Theme.m3Primary
                        font.family: Theme.iconFont
                        font.pixelSize: Theme.labelSize
                        transformOrigin: Item.Center
                    }

                    Column {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: root.player ? (root.player.trackTitle
                                || root.player.identity || "Playing") : "Nothing playing"
                            color: Theme.m3OnSurface
                            font.family: Theme.font
                            font.pixelSize: Theme.labelSize
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: root.player ? (root.player.trackArtist || "") : ""
                            color: Theme.m3OnSurfaceVariant
                            font.family: Theme.font
                            font.pixelSize: Theme.captionSize
                            elide: Text.ElideRight
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Theme.spaceXSmall

                        CanvasButton {
                            implicitHeight: Theme.spaceXLarge
                            glyph: "\uf048"
                            quiet: true
                            Accessible.name: "Previous track"
                            enabled: root.actionable && !!root.player?.canGoPrevious
                            onClicked: root.player.previous()
                        }
                        CanvasButton {
                            implicitHeight: Theme.spaceXLarge
                            glyph: root.player?.isPlaying ? "\uf04c" : "\uf04b"
                            primary: true
                            Accessible.name: root.player?.isPlaying ? "Pause" : "Play"
                            enabled: root.actionable && !!(root.player?.isPlaying ? root.player.canPause : root.player?.canPlay)
                            onClicked: root.player.togglePlaying()
                        }
                        CanvasButton {
                            implicitHeight: Theme.spaceXLarge
                            glyph: "\uf051"
                            quiet: true
                            Accessible.name: "Next track"
                            enabled: root.actionable && !!root.player?.canGoNext
                            onClicked: root.player.next()
                        }
                    }
                }
            }

            CanvasHandle {
                id: mediaHandle
                anchors.fill: parent
                z: 2
                visible: root.editing
                enabled: visible
                scene: "lock"
                screenName: root.screenName
                objectId: "media"
                layoutOrigin: Qt.point(root.naturalX(mediaEl), root.objectsTop + root.mediaTop)
                canvas: root
                editor: root.editor
                selected: root.selection === objectId
                onChosen: (id) => root.chosen(id)
            }
        }

        Item {
            id: powerEl

            width: powerRow.implicitWidth
            x: root.positionX(powerEl, powerHandle)
            y: root.positionY(powerEl, powerHandle, root.objectsTop + (root.powerTop))
            scale: (powerHandle.model.scale + powerHandle.scaleOffset)
            rotation: powerHandle.model.angle + powerHandle.angleOffset
            z: root.editing && powerHandle.selected ? 90 : powerHandle.model.layer

            height: root.option("lockShowPower") ? 38 : 0
            visible: root.showPower
            opacity: powerEl.shown ? 1 : 0
            transform: [
                LockStretch {
                    subject: powerEl
                    id: powerLift

                    rise: powerEl.shown ? 0 : Motion.lockRise

                    Behavior on rise {
                        NumberAnimation { duration: Motion.overlay; easing.type: Motion.easeOut }
                    }
                },
                DragWobble {
                    subject: powerEl
                    sample: Qt.point(powerEl.x, powerEl.y)
                    dragging: powerHandle.moving
                    grab: powerHandle.grabPoint
                }
            ]
            property bool shown: false

            Behavior on opacity {
                NumberAnimation { duration: Motion.overlay; easing.type: Motion.easeOut }
            }

            Row {
                id: powerRow
                spacing: Theme.gap
                anchors.centerIn: parent

                Repeater {
                    model: [
                        { id: "suspend", glyph: "\uf186", label: "Suspend", danger: false },
                        { id: "reboot", glyph: "\uf021", label: "Restart", danger: true },
                        { id: "shutdown", glyph: "\uf011", label: "Shut down", danger: true }
                    ]

                    delegate: Item {
                        id: powerButton

                        required property var modelData

                        width: 38
                        height: 38
                        scale: powerHold.pressed ? Motion.lockPressScale : 1
                        transformOrigin: Item.Center

                        Behavior on scale {
                            NumberAnimation { duration: Motion.press; easing.type: Motion.easeOut }
                        }

                        property real progress: 0
                        readonly property bool holding: powerHold.pressed

                        GlassCard {
                            elevated: !powerButton.holding
                            anchors.fill: parent
                            radius: height / 2
                            color: powerButton.holding
                                ? (powerButton.modelData.danger ? Theme.m3ErrorContainer : Theme.m3SecondaryContainer)
                                : (powerHover.hovered ? Theme.glassPanelHover : Theme.glassShell)
                            borderColor: powerHover.hovered
                                ? (powerButton.modelData.danger ? Theme.m3Error : Theme.m3Primary)
                                : Theme.glassBorder

                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                            Behavior on borderColor { ColorAnimation { duration: Motion.fast } }

                            Rectangle {
                                anchors {
                                    left: parent.left
                                    bottom: parent.bottom
                                    leftMargin: 5
                                    bottomMargin: 4
                                }
                                width: Math.max(0, (parent.width - 10) * powerButton.progress)
                                height: 2
                                radius: 1
                                color: powerButton.modelData.danger ? Theme.m3Error : Theme.m3Primary
                            }

                            Text {
                                anchors.centerIn: parent
                                text: powerButton.modelData.glyph
                                color: powerButton.holding
                                    ? (powerButton.modelData.danger ? Theme.m3OnErrorContainer : Theme.m3OnSecondaryContainer)
                                    : Theme.m3OnSurface
                                font.family: Theme.iconFont
                                font.pixelSize: Theme.bodySize

                                Behavior on color { ColorAnimation { duration: Motion.fast } }
                            }
                        }

                        HoverHandler {
                            id: powerHover
                            enabled: root.actionable
                            cursorShape: Qt.PointingHandCursor
                        }

                        TouchArea {
                            id: powerHold
                            anchors.fill: parent
                            enabled: root.actionable
                            cursorShape: Qt.PointingHandCursor
                            actionName: root.pendingPower === powerButton.modelData.id
                                ? "Confirm " + powerButton.modelData.label
                                : powerButton.modelData.label
                            hoverEnabled: true
                            onKeyboardActivated: {
                                const action = powerButton.modelData.id;
                                if (root.pendingPower === action)
                                    root.runPower(action);
                                else
                                    root.pendingPower = action;
                                powerConfirmation.restart();
                            }
                            onPressed: {
                                root.pendingPower = "";
                                powerFill.restart();
                            }
                            onContainsMouseChanged: {
                                if (!containsMouse) {
                                    powerFill.stop();
                                    powerButton.progress = 0;
                                } else if (pressed && root.actionable && !powerFill.running) {
                                    powerFill.restart();
                                }
                            }
                            onReleased: {
                                powerFill.stop();
                                powerButton.progress = 0;
                            }
                            onCanceled: {
                                powerFill.stop();
                                powerButton.progress = 0;
                            }
                        }

                        Controls.ToolTip.visible: root.actionable && (!powerHold.pressed
                            && (powerHover.hovered || powerHold.activeFocus))
                        Controls.ToolTip.delay: powerHold.activeFocus ? 0 : Motion.slow
                        Controls.ToolTip.text: root.pendingPower === powerButton.modelData.id
                            ? "Press again to confirm " + powerButton.modelData.label
                            : powerHold.activeFocus ? powerButton.modelData.label : "Hold to " + powerButton.modelData.label.toLowerCase()

                        // Destructive actions confirm by holding, the same
                        // gesture convention as the power menu.
                        NumberAnimation {
                            id: powerFill
                            target: powerButton
                            property: "progress"
                            to: 1
                            duration: 900
                            easing.type: Easing.Linear
                            onFinished: {
                                if (!root.actionable || !powerHold.pressed || !powerHold.containsMouse)
                                    return;
                                root.runPower(powerButton.modelData.id);
                                powerButton.progress = 0;
                            }
                        }
                    }
                }
            }

            CanvasHandle {
                id: powerHandle
                anchors.fill: parent
                z: 2
                visible: root.editing
                enabled: visible
                scene: "lock"
                screenName: root.screenName
                objectId: "power"
                layoutOrigin: Qt.point(root.naturalX(powerEl), root.objectsTop + root.powerTop)
                canvas: root
                editor: root.editor
                selected: root.selection === objectId
                onChosen: (id) => root.chosen(id)
            }
        }
    }

    Item {
        id: fieldEl

        width: Math.min(root.width - 2 * Theme.spaceLarge, 320)
        height: root.fieldHeight
        x: (root.width - width) / 2
        y: root.bottomEdge ? root.height - height - root.lockIslandInset : root.lockIslandInset
        z: 100
        property real shakeOffset: 0
        property real failGlow: 0
        property real departure: 0
        readonly property real presence: root.entry * (1 - departure)
        readonly property color statusColor: root.leaving ? Theme.green
            : root.interactive && (Lock.failed || Lock.cooling) ? Theme.m3Error
            : root.capsHint ? Theme.yellow : Theme.m3OnSurfaceVariant

        Item {
            id: fieldShaker

            width: parent.width
            height: parent.height
            x: fieldEl.shakeOffset
            y: (root.bottomEdge ? 1 : -1) * (1 - fieldEl.presence) * fieldEl.height
            opacity: fieldEl.presence
            transform: LockStretch { subject: fieldShaker }

            RectangularShadow {
                anchors.fill: fieldPlate
                topLeftRadius: fieldPlate.topLeftRadius
                topRightRadius: fieldPlate.topRightRadius
                bottomLeftRadius: fieldPlate.bottomLeftRadius
                bottomRightRadius: fieldPlate.bottomRightRadius
                color: Theme.shadowStrong
                blur: Theme.spaceSmall
            }

            GlassCard {
                id: fieldPlate

                elevated: true
                anchors.fill: fieldShaker
                radius: height / 2
                topLeftRadius: root.attached && !root.bottomEdge ? 0 : radius
                topRightRadius: topLeftRadius
                bottomLeftRadius: root.attached && root.bottomEdge ? 0 : radius
                bottomRightRadius: bottomLeftRadius
                borderColor: root.leaving ? Theme.green : Theme.shadowEdge
                Behavior on borderColor { ColorAnimation { duration: Motion.fast } }

                // A failed attempt flashes the plate red once; the shake
                // carries the same beat.
                Squircle {
                    anchors.fill: parent
                    radius: fieldPlate.radius
                    topLeftRadius: fieldPlate.topLeftRadius
                    topRightRadius: fieldPlate.topRightRadius
                    bottomLeftRadius: fieldPlate.bottomLeftRadius
                    bottomRightRadius: fieldPlate.bottomRightRadius
                    color: "transparent"
                    borderWidth: 1
                    borderColor: Theme.m3Error
                    opacity: fieldEl.failGlow
                    visible: opacity > 0
                }

                Text {
                    id: lockGlyph

                    anchors {
                        left: parent.left
                        leftMargin: Theme.spaceMedium
                        verticalCenter: parent.verticalCenter
                    }
                    text: root.leaving ? "\uf00c" : root.interactive && Lock.cooling ? "\uf023" : "\uf084"
                    color: root.leaving || (root.interactive && Lock.failed) ? fieldEl.statusColor
                        : input.activeFocus ? Theme.m3Primary : fieldEl.statusColor
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.bodySize

                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }

                TextInput {
                    id: input

                    anchors {
                        left: lockGlyph.right
                        right: submitButton.left
                        leftMargin: Theme.spaceSmall
                        rightMargin: Theme.gap
                        verticalCenter: parent.verticalCenter
                    }
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.bodySize
                    font.letterSpacing: 2
                    selectionColor: Theme.m3SecondaryContainer
                    selectedTextColor: Theme.m3OnSecondaryContainer
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    passwordMaskDelay: 0
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    focus: root.interactive
                    enabled: root.interactive && Lock.fieldEnabled
                    opacity: root.interactive && (Lock.busy || root.leaving) ? 0 : 1
                    Accessible.description: root.messageText()
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }

                    property bool syncing: false

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_CapsLock && !event.isAutoRepeat) {
                            Lock.noteKey(event.key);
                            event.accepted = false;
                        }
                    }

                    onTextChanged: {
                        if (root.interactive && !input.syncing && input.text !== Lock.password)
                            Lock.password = input.text;
                    }
                    onAccepted: {
                        if (root.actionable)
                            Lock.submit();
                    }

                    Connections {
                        target: Lock

                        function onPasswordChanged() {
                            if (!root.interactive || input.text === Lock.password)
                                return;
                            input.syncing = true;
                            input.text = Lock.password;
                            input.syncing = false;
                        }

                        function onFieldEnabledChanged() {
                            if (Lock.fieldEnabled && root.interactive)
                                input.forceActiveFocus();
                        }
                    }
                }

                Text {
                    anchors {
                        left: lockGlyph.right
                        right: submitButton.left
                        leftMargin: Theme.spaceSmall
                        verticalCenter: parent.verticalCenter
                    }
                    opacity: input.text === "" || (root.interactive && (Lock.busy || root.leaving)) ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    text: root.messageText()
                    elide: Text.ElideRight
                    color: fieldEl.statusColor
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                }

                CanvasButton {
                    id: submitButton
                    anchors {
                        right: parent.right
                        rightMargin: Theme.spaceXSmall
                        verticalCenter: parent.verticalCenter
                    }
                    implicitHeight: Theme.spaceXLarge
                    glyph: "\uf061"
                    primary: enabled
                    quiet: true
                    Accessible.name: "Unlock"
                    enabled: root.actionable && Lock.fieldEnabled && Lock.password.length > 0
                    onClicked: Lock.submit()
                }
            }
        }

        SequentialAnimation {
            id: shake

            NumberAnimation { target: fieldEl; property: "shakeOffset"; to: -7; duration: 55 }
            NumberAnimation { target: fieldEl; property: "shakeOffset"; to: 7; duration: 80 }
            NumberAnimation { target: fieldEl; property: "shakeOffset"; to: -4; duration: 80 }
            NumberAnimation { target: fieldEl; property: "shakeOffset"; to: 0; duration: 90 }
        }

        SequentialAnimation {
            id: failFlash

            NumberAnimation { target: fieldEl; property: "failGlow"; to: 1; duration: Motion.instant }
            NumberAnimation {
                target: fieldEl
                property: "failGlow"
                to: 0
                duration: Motion.lockFlash
                easing.type: Motion.easeOut
            }
        }

        SequentialAnimation {
            id: successExit
            PauseAnimation { duration: Motion.lockResultHold }
            NumberAnimation {
                target: fieldEl
                property: "departure"
                to: 1
                duration: Motion.lockExit
                easing.type: Easing.InCubic
            }
        }

        Connections {
            target: Lock
            enabled: root.interactive

            function onFailedChanged() {
                if (Lock.failed) {
                    shake.restart();
                    failFlash.restart();
                }
            }

            function onUnlockingChanged() {
                if (Lock.unlocking)
                    successExit.restart();
            }
        }

    }

    // One heartbeat for the clock and the cooldown countdown. The preview runs
    // it too, so the time is never a frozen string.
    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // A monitor can be unplugged while locked; keep focus on the field of the
    // surface that still exists.
    onInteractiveChanged: {
        if (root.interactive)
            Qt.callLater(() => input.forceActiveFocus());
    }
}
