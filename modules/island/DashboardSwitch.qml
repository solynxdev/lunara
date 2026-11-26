import "../.."
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: setting

    required property string label
    required property bool checked
    property string detail: ""
    signal toggled()
    signal openDetails()

    Text {
        Layout.fillWidth: true
        text: setting.label
        font.family: Theme.font
        font.pixelSize: Theme.bodySize
        color: Theme.m3OnSurface
        elide: Text.ElideRight
    }
    ToggleSwitch {
        accessibleLabel: setting.label
        checked: setting.checked
        onToggled: setting.toggled()
    }
    CanvasButton {
        visible: setting.detail !== ""
        text: "Details"
        Accessible.name: setting.detail
        onClicked: setting.openDetails()
    }
}
