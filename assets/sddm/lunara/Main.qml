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
                font.pixelSize: 11
                color: root.accent
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "lunara"
                color: root.foreground
                font.family: "monospace"
                font.pixelSize: 23
                font.weight: Font.DemiBold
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
                palette.text: root.foreground
                palette.buttonText: root.foreground
                palette.button: "#282e39"
                palette.base: "#272d38"
                enabled: !root.submitting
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
