import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects
import "shapes" as Shapes
import "LockLayout.js" as LockLayout

Item {
    id: root

    width: 1280
    height: 720

    function value(key, fallback) {
        const supplied = config.stringValue(key);
        return supplied === "" ? fallback : supplied;
    }

    function number(key, fallback, minimum, maximum) {
        const parsed = Number(value(key, fallback));
        return Number.isFinite(parsed) ? Math.max(minimum, Math.min(maximum, parsed)) : fallback;
    }

    function flag(key, fallback) {
        return String(value(key, fallback)).toLowerCase() === "true";
    }

    function objectLayout() {
        try {
            const layouts = JSON.parse(Qt.atob(value("layout", "e30=")));
            return layouts[Screen.name] ?? layouts.default ?? {};
        } catch (_) {
            return {};
        }
    }

    readonly property var layout: objectLayout()
    readonly property bool dark: flag("dark", true)
    readonly property color baseColor: value("base", "#1e1e2e")
    readonly property color mantle: value("mantle", "#181825")
    readonly property color accent: value("accent", "#c4ffb0")
    readonly property color onAccent: value("onAccent", "#11111b")
    readonly property color foreground: value("foreground", "#cdd6f4")
    readonly property color secondaryText: value("secondaryText", "#a6adc8")
    readonly property color surfaceLow: value("surfaceLow", "#181825")
    readonly property color surfaceHigh: value("surfaceHigh", "#313244")
    readonly property color errorColor: value("errorColor", "#f38ba8")
    readonly property color successColor: value("successColor", "#a6e3a1")
    readonly property color glassShell: Qt.alpha(dark ? mantle : value("surface", "#1e1e2e"), dark ? 0.74 : 0.96)
    readonly property color glassPanel: Qt.alpha(dark ? surfaceHigh : surfaceLow, dark ? 0.32 : 0.91)
    readonly property color glassBorder: dark ? Qt.rgba(0.94, 0.97, 1, 0.16) : Qt.rgba(0.16, 0.19, 0.24, 0.17)
    readonly property color shadowEdge: "#8011111b"
    readonly property string uiFont: value("fontFamily", sans.name || "sans-serif")
    readonly property string displayFont: value("fontFamily", rounded.name || uiFont)
    readonly property string iconFont: "JetBrainsMono Nerd Font"
    readonly property bool minimal: flag("minimal", true)
    readonly property bool showAvatar: !minimal && flag("showAvatar", true)
    readonly property bool showPower: !minimal && flag("showPower", true)
    readonly property bool bottomEdge: value("edge", "top") === "bottom"
    readonly property bool attached: flag("attached", true)
    readonly property bool reducedMotion: flag("reduceMotion", false)
    readonly property real edgeInset: attached ? 0 : number("margin", 8, 0, 64)
    readonly property real alignment: value("alignment", "center") === "left" ? 0
        : value("alignment", "center") === "right" ? 1 : 0.5
    readonly property real avatarSize: LockLayout.avatarSize(height)
    readonly property real clockSize: LockLayout.clockSize(height)
    readonly property real avatarBand: showAvatar ? avatarSize + 16 : 0
    readonly property real powerTop: avatarBand + clock.height + date.height + 24
    readonly property real objectsTop: Math.max(16,
        (height - (minimal ? clock.height + date.height : powerTop + (showPower ? 38 : 0))) / 2)
    readonly property bool typing: !collectingUser && !submitting && !leaving && input.activeFocus && input.length > 0
    readonly property string statusText: leaving ? "Unlocked" : submitting ? "Checking…"
        : errorText || (collectingUser ? "Username" : "Password")

    property date now: new Date()
    property string username: userModel.lastUser || ""
    property bool collectingUser: username.length === 0
    property bool submitting: false
    property bool leaving: false
    property string errorText: ""
    property real entry: 0
    property string pendingPower: ""

    FontLoader { id: sans; source: "fonts/GoogleSansFlex.ttf" }
    FontLoader { id: rounded; source: "fonts/Fredoka.ttf" }

    function duration(ms) { return reducedMotion ? 0 : ms; }

    function position(item, key, naturalY) {
        const state = layout[key] || {};
        const x = LockLayout.naturalX(width, item.width, alignment) + (state.x || 0) * width;
        return Qt.point(Math.max(0, Math.min(width - item.width, x)),
            Math.max(0, Math.min(height - item.height, naturalY + (state.y || 0) * height)));
    }

    function chooseUser() {
        errorText = "";
        input.clear();
        collectingUser = true;
        input.text = username;
        input.forceActiveFocus();
        input.selectAll();
    }

    function submit() {
        if (submitting || leaving || !input.length)
            return;
        if (collectingUser) {
            const name = input.text.trim();
            if (!name)
                return;
            username = name;
            input.clear();
            collectingUser = false;
            errorText = "";
            return;
        }
        if (sessions.currentIndex < 0) {
            errorText = "No desktop session available";
            input.clear();
            return;
        }
        errorText = "";
        submitting = true;
        sddm.login(username, input.text, sessions.currentIndex);
    }

    function power(action) {
        pendingPower = "";
        if (action === "sleep" && sddm.canSuspend)
            sddm.suspend();
        else if (action === "restart" && sddm.canReboot)
            sddm.reboot();
        else if (action === "off" && sddm.canPowerOff)
            sddm.powerOff();
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.submitting = false;
            root.errorText = "Incorrect username or password";
            input.clear();
            input.forceActiveFocus();
            failFlash.restart();
            if (!root.reducedMotion)
                shake.restart();
        }
        function onLoginSucceeded() {
            root.leaving = true;
            input.clear();
        }
    }

    Component.onCompleted: {
        input.forceActiveFocus();
        arrival.start();
    }

    NumberAnimation {
        id: arrival
        target: root
        property: "entry"
        to: 1
        duration: root.duration(300)
        easing.type: Easing.OutCubic
    }

    Timer { interval: 1000; running: root.visible; repeat: true; onTriggered: root.now = new Date() }
    Timer { id: clearPending; interval: 4000; onTriggered: root.pendingPower = "" }

    LockBackdrop {
        anchors.fill: parent
        baseColor: root.baseColor
        mantleColor: root.mantle
        wallpaper: root.value("background", "")
        themeBackdrop: root.value("background", "") === ""
        blur: root.number("blur", 45, 0, 80)
        dim: root.number("dim", 55, 0, 85)
        entry: root.entry
        leaving: root.leaving
    }

    Item {
        anchors.fill: parent
        opacity: root.leaving ? 0 : root.entry * (root.typing ? 0.50 : 1)
        transform: Translate { y: (1 - root.entry) * 7 }
        Behavior on opacity { NumberAnimation { duration: root.duration(240); easing.type: Easing.OutCubic } }

        Rectangle {
            id: avatar

            readonly property point at: root.position(avatar, "avatar", root.objectsTop)
            x: at.x
            y: at.y
            width: root.avatarSize
            height: width
            visible: root.showAvatar
            radius: width / 2
            color: root.glassPanel
            border.color: root.glassBorder
            scale: (root.layout.avatar?.scale ?? 1) * (root.typing ? 0.98 : 1)
            rotation: root.layout.avatar?.angle ?? 0
            z: root.layout.avatar?.layer ?? 0

            Text {
                anchors.centerIn: parent
                text: LockLayout.initials(root.username)
                color: root.foreground
                font.family: root.uiFont
                font.pixelSize: Math.round(root.avatarSize * 0.36)
                font.weight: Font.Medium
                font.letterSpacing: 1
            }
        }

        Text {
            id: clock

            readonly property point at: root.position(clock, "clock", root.objectsTop + root.avatarBand)
            x: at.x
            y: at.y
            width: Math.min(root.width, implicitWidth)
            text: Qt.formatTime(root.now, LockLayout.clockFormat(root.flag("clock24Hour", true), root.flag("seconds", false)))
            color: root.foreground
            font.family: root.displayFont
            font.pixelSize: root.clockSize
            font.weight: Font.Bold
            font.variableAxes: root.displayFont === rounded.name ? ({ wght: 700 }) : ({})
            scale: (root.layout.clock?.scale ?? 1) * (root.typing ? 0.98 : 1)
            rotation: root.layout.clock?.angle ?? 0
            z: root.layout.clock?.layer ?? 0
        }

        Text {
            id: date

            readonly property point at: root.position(date, "date", root.objectsTop + root.avatarBand + clock.height)
            x: at.x
            y: at.y
            width: Math.min(root.width, implicitWidth)
            text: Qt.formatDate(root.now, "dddd d MMMM")
            color: root.secondaryText
            font.family: root.uiFont
            font.pixelSize: 12
            font.letterSpacing: 1.2
            scale: (root.layout.date?.scale ?? 1) * (root.typing ? 0.98 : 1)
            rotation: root.layout.date?.angle ?? 0
            z: root.layout.date?.layer ?? 0
        }

        Row {
            id: powerRow

            readonly property point at: root.position(powerRow, "power", root.objectsTop + root.powerTop)
            x: at.x
            y: at.y
            visible: root.showPower
            spacing: 8
            scale: root.layout.power?.scale ?? 1
            rotation: root.layout.power?.angle ?? 0
            z: root.layout.power?.layer ?? 0

            Repeater {
                model: [
                    { action: "sleep", glyph: "\uf186", label: "Suspend", available: sddm.canSuspend },
                    { action: "restart", glyph: "\uf021", label: "Restart", available: sddm.canReboot },
                    { action: "off", glyph: "\uf011", label: "Shut down", available: sddm.canPowerOff }
                ]
                delegate: Controls.AbstractButton {
                    id: button
                    required property var modelData
                    property real progress: 0
                    width: 38
                    height: 38
                    hoverEnabled: true
                    enabled: modelData.available && !root.submitting && !root.leaving
                    text: modelData.label
                    onPressed: {
                        if (hovered)
                            hold.restart();
                    }
                    onReleased: hold.stop()
                    onCanceled: hold.stop()
                    onHoveredChanged: if (!hovered) hold.stop()
                    onClicked: {
                        if (!visualFocus)
                            return;
                        if (root.pendingPower === modelData.action)
                            root.power(modelData.action);
                        else
                            root.pendingPower = modelData.action;
                        clearPending.restart();
                    }
                    HoverHandler { cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    Controls.ToolTip.visible: enabled && (hovered || visualFocus) && !down
                    Controls.ToolTip.text: root.pendingPower === modelData.action ? "Press again to confirm"
                        : visualFocus ? text : "Hold to " + text.toLowerCase()
                    NumberAnimation {
                        id: hold
                        target: button
                        property: "progress"
                        from: 0
                        to: 1
                        duration: 900
                        onFinished: if (button.down && button.hovered) root.power(button.modelData.action)
                        onStopped: button.progress = 0
                    }
                    contentItem: Text {
                        text: button.modelData.glyph
                        color: button.enabled ? root.foreground : root.secondaryText
                        font.family: root.iconFont
                        font.pixelSize: 14
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: height / 2
                        color: button.hovered ? root.glassPanel : root.glassShell
                        border.color: button.visualFocus ? root.accent : root.glassBorder
                        Rectangle {
                            x: 5
                            y: parent.height - 6
                            width: (parent.width - 10) * button.progress
                            height: 2
                            radius: 1
                            color: root.accent
                        }
                    }
                }
            }
        }
    }

    Item {
        id: notch

        width: LockLayout.fieldWidth(root.width)
        height: LockLayout.fieldHeight(root.height)
        x: (root.width - width) / 2 + shakeOffset
        y: (root.bottomEdge ? root.height - height - root.edgeInset : root.edgeInset)
            + (root.bottomEdge ? 1 : -1) * (1 - root.entry) * height
        opacity: root.leaving ? 0 : root.entry
        z: 2
        property real shakeOffset: 0
        property real errorFlash: 0
        Behavior on opacity { NumberAnimation { duration: root.duration(240) } }

        RectangularShadow {
            anchors.fill: plate
            topLeftRadius: plate.topLeftRadius
            topRightRadius: plate.topRightRadius
            bottomLeftRadius: plate.bottomLeftRadius
            bottomRightRadius: plate.bottomRightRadius
            color: root.shadowEdge
            blur: 12
        }

        Shapes.Squircle {
            id: plate
            anchors.fill: parent
            radius: height / 2
            topLeftRadius: root.attached && !root.bottomEdge ? 0 : radius
            topRightRadius: topLeftRadius
            bottomLeftRadius: root.attached && root.bottomEdge ? 0 : radius
            bottomRightRadius: bottomLeftRadius
            color: root.glassShell
            sheen: Qt.rgba(0.93, 0.96, 1, root.dark ? 0.10 : 0.22)
            borderWidth: 1
            borderColor: root.leaving ? root.successColor
                : Qt.tint(root.shadowEdge, Qt.alpha(root.errorColor, notch.errorFlash))

            Text {
                id: keyIcon
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: root.leaving ? "\uf00c" : "\uf084"
                color: root.leaving ? root.successColor : root.errorText ? root.errorColor
                    : input.activeFocus ? root.accent : root.secondaryText
                font.family: root.iconFont
                font.pixelSize: 14
            }

            TextInput {
                id: input
                anchors.left: keyIcon.right
                anchors.leftMargin: 12
                anchors.right: submitButton.left
                anchors.rightMargin: 8
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: root.foreground
                font.family: root.uiFont
                font.pixelSize: 14
                font.letterSpacing: 2
                selectionColor: root.accent
                selectedTextColor: root.onAccent
                echoMode: root.collectingUser ? TextInput.Normal : TextInput.Password
                passwordCharacter: "●"
                passwordMaskDelay: 0
                clip: true
                inputMethodHints: root.collectingUser ? Qt.ImhNoPredictiveText
                    : Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                readOnly: root.submitting || root.leaving
                opacity: readOnly ? 0 : 1
                Accessible.name: root.collectingUser ? "Username" : "Password"
                Accessible.description: root.statusText
                onTextEdited: root.errorText = ""
                onAccepted: root.submit()
            }

            Text {
                anchors.left: input.left
                anchors.right: input.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.statusText
                visible: !input.length || input.readOnly
                elide: Text.ElideRight
                color: root.leaving ? root.successColor : root.errorText ? root.errorColor : root.secondaryText
                font.family: root.uiFont
                font.pixelSize: 11
            }

            Controls.Button {
                id: submitButton
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                enabled: input.length > 0 && !root.submitting && !root.leaving
                Accessible.name: root.collectingUser ? "Continue" : "Sign in"
                onClicked: root.submit()
                HoverHandler { cursorShape: submitButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                contentItem: Text {
                    text: "\uf061"
                    color: submitButton.enabled ? root.onAccent : root.foreground
                    font.family: root.iconFont
                    font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: height / 2
                    color: submitButton.enabled ? root.accent : "transparent"
                    border.color: submitButton.visualFocus ? root.foreground : "transparent"
                    scale: submitButton.down ? 0.96 : 1
                    Behavior on scale { NumberAnimation { duration: root.duration(120); easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: root.duration(120) } }
                }
            }
        }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: notch; property: "shakeOffset"; to: -7; duration: 55 }
            NumberAnimation { target: notch; property: "shakeOffset"; to: 7; duration: 80 }
            NumberAnimation { target: notch; property: "shakeOffset"; to: -4; duration: 80 }
            NumberAnimation { target: notch; property: "shakeOffset"; to: 0; duration: 90 }
        }
        SequentialAnimation {
            id: failFlash
            NumberAnimation { target: notch; property: "errorFlash"; to: 1; duration: root.duration(80) }
            NumberAnimation { target: notch; property: "errorFlash"; to: 0; duration: root.duration(700); easing.type: Easing.OutCubic }
        }
    }

    Controls.Button {
        id: optionsButton
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 12
        z: 2
        width: 38
        height: 38
        text: "Session options"
        Accessible.name: text
        enabled: !root.submitting && !root.leaving
        hoverEnabled: true
        opacity: hovered || visualFocus || options.opened ? 1 : 0
        onClicked: options.open()
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Controls.ToolTip.visible: hovered && !options.opened
        Controls.ToolTip.delay: 350
        Controls.ToolTip.text: text
        Behavior on opacity { NumberAnimation { duration: root.duration(120) } }
        contentItem: Text {
            text: "\uf013"
            color: root.foreground
            font.family: root.iconFont
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: root.glassShell
            border.color: optionsButton.visualFocus ? root.accent : root.glassBorder
        }
    }

    Shortcut { sequence: "F2"; enabled: optionsButton.enabled; onActivated: options.open() }

    Controls.Popup {
        id: options
        x: root.width - width - 12
        y: root.height - height - 58
        width: Math.min(268, root.width - 24)
        padding: 12
        focus: true
        onClosed: input.forceActiveFocus()
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: root.duration(140) }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: root.duration(100) }
        }
        background: Rectangle { radius: 18; color: root.surfaceLow; border.color: root.glassBorder }
        contentItem: Column {
            spacing: 8

            Controls.ComboBox {
                id: sessions
                width: parent.width
                height: 40
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : count > 0 ? 0 : -1
                Accessible.name: "Desktop session"
                leftPadding: 14
                rightPadding: 34
                font.family: root.uiFont
                hoverEnabled: true
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                contentItem: Text {
                    text: sessions.displayText
                    color: root.foreground
                    font: sessions.font
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                indicator: Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "▾"
                    color: root.accent
                    rotation: sessions.popup.visible ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: root.duration(140); easing.type: Easing.OutCubic } }
                }
                background: Rectangle {
                    radius: height / 2
                    color: sessions.hovered ? root.glassPanel : root.surfaceHigh
                    border.color: sessions.visualFocus ? root.accent : "transparent"
                    Behavior on color { ColorAnimation { duration: root.duration(120) } }
                }
                delegate: Controls.ItemDelegate {
                    required property int index
                    required property string name
                    width: ListView.view.width
                    height: 36
                    leftPadding: 12
                    text: name
                    highlighted: index === sessions.highlightedIndex
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    contentItem: Text {
                        text: parent.text
                        color: root.foreground
                        verticalAlignment: Text.AlignVCenter
                        font.family: root.uiFont
                        elide: Text.ElideRight
                    }
                    background: Rectangle {
                        radius: height / 2
                        color: parent.highlighted || parent.hovered ? root.surfaceHigh : "transparent"
                    }
                }
                popup: Controls.Popup {
                    y: sessions.height + 4
                    width: sessions.width
                    height: Math.min(188, sessions.count * 36 + 8)
                    margins: 8
                    padding: 4
                    background: Rectangle { radius: 16; color: root.surfaceLow; border.color: root.glassBorder }
                    contentItem: ListView {
                        clip: true
                        model: sessions.delegateModel
                        currentIndex: sessions.highlightedIndex
                        boundsBehavior: Flickable.StopAtBounds
                        Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
                    }
                }
            }

            Controls.Button {
                width: parent.width
                height: 36
                text: "Switch user"
                onClicked: {
                    options.close();
                    root.chooseUser();
                }
                id: switchUserButton
                font.family: root.uiFont
                hoverEnabled: true
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                contentItem: Text {
                    text: switchUserButton.text
                    color: root.foreground
                    font: switchUserButton.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: height / 2
                    color: switchUserButton.hovered ? root.glassPanel : root.surfaceHigh
                    border.color: switchUserButton.visualFocus ? root.accent : "transparent"
                    Behavior on color { ColorAnimation { duration: root.duration(120) } }
                }
            }
        }
    }
}
