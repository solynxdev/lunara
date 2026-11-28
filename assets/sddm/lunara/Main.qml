import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1280
    height: 720
    color: "#101218"

    property bool submitting: false
    property string errorText: ""
    readonly property color accent: config.stringValue("accent") || "#c5f4dc"
    readonly property color foreground: "#e6e8ef"

    function login() {
        if (submitting || !username.text.trim() || !password.text.length)
            return;
        errorText = "";
        submitting = true;
        sddm.login(username.text.trim(), password.text, sessions.currentIndex);
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.submitting = false;
            root.errorText = "Sign-in failed. Check your username and password.";
            password.clear();
            password.forceActiveFocus();
        }
    }

    Image {
        anchors.fill: parent
        source: config.stringValue("background")
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#661a202c" }
            GradientStop { position: 1; color: "#e6101218" }
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(390, parent.width - 32)
        height: form.implicitHeight + 52
        radius: 28
        color: "#ed1d2029"
        border.color: "#43505c"

        ColumnLayout {
            id: form
            anchors.centerIn: parent
            width: parent.width - 52
            spacing: 12

            LunaraMark {
                Layout.alignment: Qt.AlignHCenter
                availableWidth: form.width
                color: root.accent
            }

            LoginField {
                id: username
                Layout.fillWidth: true
                text: userModel.lastUser
                placeholderText: "Username"
                Accessible.name: "Username"
                enabled: !root.submitting
                onAccepted: password.forceActiveFocus()
            }
            LoginField {
                id: password
                Layout.fillWidth: true
                placeholderText: "Password"
                Accessible.name: "Password"
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                enabled: !root.submitting
                onAccepted: root.login()
            }
            ComboBox {
                id: sessions
                Layout.fillWidth: true
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex
                Accessible.name: "Desktop session"
                implicitHeight: 44
                leftPadding: 14
                rightPadding: 44
                hoverEnabled: true
                enabled: !root.submitting
                HoverHandler { cursorShape: Qt.PointingHandCursor }

                contentItem: Text {
                    text: sessions.displayText
                    color: root.foreground
                    font.pixelSize: 14
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                indicator: Text {
                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    text: "▾"
                    color: root.accent
                    rotation: sessions.popup.visible ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }

                background: Rectangle {
                    radius: height / 2
                    color: sessions.down ? "#35424a" : sessions.hovered ? "#2e3642" : "#282e39"
                    border.color: sessions.visualFocus ? root.accent : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                delegate: ItemDelegate {
                    id: sessionOption
                    required property int index
                    required property string name
                    readonly property bool selected: index === sessions.currentIndex
                    width: ListView.view.width
                    height: 40
                    leftPadding: 14
                    rightPadding: 14
                    text: name
                    highlighted: index === sessions.highlightedIndex
                    hoverEnabled: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    contentItem: RowLayout {
                        Text {
                            Layout.fillWidth: true
                            text: sessionOption.name
                            color: root.foreground
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            opacity: sessionOption.selected ? 1 : 0
                            text: "✓"
                            color: root.accent
                        }
                    }

                    background: Rectangle {
                        radius: height / 2
                        color: sessionOption.selected || sessionOption.highlighted || sessionOption.hovered ? "#35424a" : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                }

                popup: Popup {
                    y: sessions.height + 6
                    width: sessions.width
                    height: Math.min(212, sessions.count * 40 + 12)
                    padding: 6
                    margins: 10
                    transformOrigin: Item.Top
                    enter: Transition {
                        ParallelAnimation {
                            NumberAnimation { property: "opacity"; from: 0.7; to: 1; duration: 120 }
                            NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: 160; easing.type: Easing.OutCubic }
                        }
                    }
                    exit: Transition {
                        NumberAnimation { property: "opacity"; to: 0; duration: 120 }
                    }
                    contentItem: ListView {
                        clip: true
                        model: sessions.delegateModel
                        currentIndex: sessions.highlightedIndex
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollIndicator.vertical: ScrollIndicator {}
                    }
                    background: Rectangle {
                        radius: 18
                        color: "#272d38"
                        border.color: "#43505c"
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.errorText !== ""
                text: root.errorText
                wrapMode: Text.WordWrap
                color: "#ffb4ab"
                font.pixelSize: 13
            }

            Button {
                id: signIn
                Layout.fillWidth: true
                implicitHeight: 44
                text: root.submitting ? "Signing in…" : "Sign in"
                enabled: !root.submitting && username.text.trim().length > 0 && password.text.length > 0
                onClicked: root.login()
                contentItem: Text {
                    text: signIn.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: signIn.enabled ? "#11211a" : root.foreground
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
                background: Rectangle {
                    color: signIn.enabled ? root.accent : "#35424a"
                    border.color: signIn.visualFocus ? "#ffffff" : "transparent"
                    radius: height / 2
                }
            }
        }
    }

    Component.onCompleted: (username.text ? password : username).forceActiveFocus()

    component LoginField: TextField {
        id: field
        implicitHeight: 44
        leftPadding: 14
        rightPadding: 14
        color: root.foreground
        placeholderTextColor: "#acb5c6"
        selectionColor: root.accent
        selectedTextColor: "#11211a"
        font.pixelSize: 15
        background: Rectangle {
            radius: height / 2
            color: "#141922"
            border.color: field.activeFocus ? root.accent : "#4a5360"
        }
    }
}
