import "../.."
import QtQuick

SettingRow {
    id: row

    required property var editor
    property real low: 0
    property real high: 100
    property real step: 1
    property int decimals: 0
    property real amount: 0
    property string suffix: ""
    signal changed(real value)

    width: parent.width
    contentWidth: Math.min(138, width * 0.48)

    ValueSlider {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: row.contentWidth
        from: row.low
        to: row.high
        value: row.amount
        step: row.step
        decimals: row.decimals
        suffix: row.suffix
        onMoved: (value) => row.changed(value)
        onGestureStarted: row.editor.beginGesture()
        onGestureFinished: (canceled) => row.editor.finishGesture(canceled)
    }
}
