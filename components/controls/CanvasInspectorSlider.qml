import "../.."
import QtQuick

SettingRow {
    id: row

    property int low: 0
    property int high: 100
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
        suffix: row.suffix
        onMoved: (value) => row.changed(value)
    }
}
