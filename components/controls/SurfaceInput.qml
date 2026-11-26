import "../.."
import QtQuick
import QtQuick.Controls as Controls

Controls.TextField {
    id: field

    property string glyph: ""

    implicitHeight: Theme.controlHeight
    implicitWidth: 190
    leftPadding: glyph === "" ? Theme.spaceMedium : Theme.spaceXLarge + Theme.gap
    rightPadding: Theme.spaceMedium
    color: Theme.m3OnSurface
    placeholderTextColor: Theme.m3OnSurfaceVariant
    selectionColor: Theme.m3SecondaryContainer
    selectedTextColor: Theme.m3OnSecondaryContainer
    font.family: Theme.font
    font.pixelSize: Theme.bodySize
    selectByMouse: true
    Accessible.name: parent?.controlLabel || placeholderText

    background: Rectangle {
        radius: height / 2
        color: Theme.glassInset
        border.width: 1
        border.color: field.activeFocus ? Theme.m3Primary : Theme.glassBorder
        Behavior on border.color { ColorAnimation { duration: Motion.fast } }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spaceMedium
            anchors.verticalCenter: parent.verticalCenter
            text: field.glyph
            visible: text !== ""
            color: field.activeFocus ? Theme.m3Primary : Theme.m3OnSurfaceVariant
            font.family: Theme.iconFont
            font.pixelSize: Theme.labelSize
        }
    }
}
