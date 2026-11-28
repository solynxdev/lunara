pragma ComponentBehavior: Bound
import "../.."
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Controls.ComboBox {
    id: root

    property bool preferAbove: false
    property real menuHeight: 236
    property real menuMinWidth: 176
    readonly property real windowWidth: Window.window?.width ?? 10000
    readonly property point scenePosition: mapToItem(null, 0, 0)
    readonly property real availableAbove: Math.max(0, scenePosition.y - Theme.gap)
    readonly property real availableBelow: Math.max(0, (Window.window?.height ?? 0) - scenePosition.y - height - Theme.gap)
    readonly property bool opensAbove: preferAbove || (availableBelow < menuHeight && availableAbove > availableBelow)
    readonly property real optionHeight: Theme.controlHeight
    readonly property real menuPadding: Theme.spaceXSmall

    implicitHeight: Theme.controlHeight
    leftPadding: Theme.spaceMedium
    rightPadding: Theme.controlHeight
    font.family: Theme.font
    font.pixelSize: Theme.labelSize
    font.weight: Theme.weightMedium
    hoverEnabled: true

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    contentItem: Text {
        text: root.displayText
        font: root.font
        color: root.popup.visible ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Text {
        anchors.right: parent.right
        anchors.rightMargin: Theme.spaceMedium
        anchors.verticalCenter: parent.verticalCenter
        text: "\uf078"
        color: root.popup.visible ? Theme.m3OnSecondaryContainer : Theme.m3OnSurfaceVariant
        font.family: Theme.iconFont
        font.pixelSize: Theme.captionSize
        rotation: root.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: Motion.release; easing.type: Motion.easeOut } }
    }

    background: Rectangle {
        radius: height / 2
        color: root.down || root.popup.visible ? Theme.m3SecondaryContainer
            : root.hovered ? Theme.glassPanelHover : Theme.m3SurfaceHigh
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.m3Primary
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }

    delegate: Controls.ItemDelegate {
        id: option

        required property int index
        required property var modelData
        readonly property bool selected: index === root.currentIndex
        width: ListView.view?.width ?? root.width
        height: root.optionHeight
        leftPadding: Theme.spaceMedium
        rightPadding: Theme.spaceMedium
        highlighted: index === root.highlightedIndex
        hoverEnabled: true

        HoverHandler { cursorShape: Qt.PointingHandCursor }

        contentItem: RowLayout {
            spacing: Theme.gap

            Text {
                Layout.fillWidth: true
                text: root.textRole ? option.modelData[root.textRole] : option.modelData
                textFormat: Text.PlainText
                color: option.selected || option.highlighted || option.hovered
                    ? Theme.m3OnSecondaryContainer : Theme.m3OnSurface
                font: root.font
                elide: Text.ElideRight
            }

            Text {
                opacity: option.selected ? 1 : 0
                text: "\uf00c"
                color: Theme.m3OnSecondaryContainer
                font.family: Theme.iconFont
                font.pixelSize: Theme.captionSize
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            }
        }

        background: Rectangle {
            radius: height / 2
            color: option.selected || option.highlighted || option.hovered
                ? Theme.m3SecondaryContainer : "transparent"
            Behavior on color { ColorAnimation { duration: Motion.fast } }
        }
    }

    popup: Controls.Popup {
        id: menu

        y: root.opensAbove ? -height - Theme.spaceXSmall : root.height + Theme.spaceXSmall
        width: Math.min(root.windowWidth, Math.max(root.width, root.menuMinWidth))
        height: Math.min(root.count * root.optionHeight + 2 * padding,
            root.menuHeight, Math.max(root.optionHeight + 2 * padding,
                root.opensAbove ? root.availableAbove : root.availableBelow))
        padding: root.menuPadding
        margins: Theme.spaceXSmall
        popupType: Controls.Popup.Item
        transformOrigin: root.opensAbove ? Item.BottomLeft : Item.TopLeft

        enter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0.65; to: 1; duration: Motion.fast }
                NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Motion.release; easing.type: Motion.easeOut }
            }
        }

        exit: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 0; duration: Motion.fast }
                NumberAnimation { property: "scale"; to: 0.96; duration: Motion.fast; easing.type: Motion.easeOut }
            }
        }

        onOpened: options.positionViewAtIndex(Math.max(0, root.currentIndex), ListView.Contain)

        contentItem: ListView {
            id: options

            clip: true
            model: menu.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: EdgeScrollbar {}
        }

        background: Rectangle {
            radius: Theme.radiusMenu
            color: Theme.m3SurfaceHigh
            border.width: 1
            border.color: Theme.m3OutlineVariant
        }
    }
}
