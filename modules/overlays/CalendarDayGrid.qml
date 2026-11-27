pragma ComponentBehavior: Bound
import "../.."
import QtQuick
import QtQuick.Layouts

GridLayout {
    id: days

    required property string start
    required property string mode
    required property string daySelection
    required property string calendarMonth
    signal dayChosen(string day, bool addEvent)
    columns: 7
    columnSpacing: 3
    rowSpacing: 3
    uniformCellWidths: true
    uniformCellHeights: false

    component Label: Text {
        color: Theme.m3OnSurface
        font.family: Theme.font
        font.pixelSize: Theme.bodySize
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    Repeater {
        model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        Label {
            required property string modelData
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: modelData
            color: Theme.m3OnSurfaceVariant
        }
    }

    Repeater {
        model: days.mode === "month" ? 42 : 7
        Rectangle {
            id: cell
            required property int index
            readonly property string day: CalendarEvents.addDays(days.start, index)
            readonly property var events: CalendarEvents.eventsOn(day)
            readonly property bool selected: day === days.daySelection
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 28
            radius: Theme.radiusXs
            color: selected ? Theme.m3PrimaryContainer
                : hit.containsMouse ? Theme.glassPanelHover : Theme.glassPanel
            border.width: day === CalendarEvents.today() ? 1 : 0
            border.color: Theme.m3Primary

            Behavior on color { ColorAnimation { duration: Motion.fast } }

            Column {
                id: eventColumn
                anchors.fill: parent
                anchors.margins: 4
                spacing: 2
                clip: true

                Label {
                    width: parent.width
                    text: Number(cell.day.slice(8))
                    color: cell.selected ? Theme.m3OnPrimaryContainer : Theme.m3OnSurface
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    opacity: days.mode === "month" && cell.day.slice(0, 7) !== days.calendarMonth ? 0.62 : 1
                }

                Repeater {
                    model: cell.events.slice(0, days.mode === "week" ? Math.max(1, Math.floor((cell.height - 35) / 22)) : 1)
                    Rectangle {
                        required property var modelData
                        width: eventColumn.width
                        height: 19
                        radius: 5
                        color: Theme.m3SecondaryContainer
                        NumberAnimation on opacity {
                            from: 0
                            to: 1
                            duration: Motion.contentIn
                            easing.type: Motion.easeOut
                        }

                        Label {
                            anchors.fill: parent
                            anchors.leftMargin: 4
                            verticalAlignment: Text.AlignVCenter
                            text: parent.modelData.title
                            color: Theme.m3OnSecondaryContainer
                            font.pixelSize: Theme.captionSize
                        }
                    }
                }

                Label {
                    width: parent.width
                    visible: cell.events.length > 1 && days.mode === "month"
                    text: "+" + (cell.events.length - 1)
                    font.pixelSize: Theme.captionSize
                }
            }

            TouchArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                actionName: "Select " + cell.day
                cursorShape: Qt.PointingHandCursor
                onClicked: days.dayChosen(cell.day, false)
                onDoubleClicked: days.dayChosen(cell.day, true)
                onKeyboardActivated: days.dayChosen(cell.day, false)
            }
        }
    }
}
