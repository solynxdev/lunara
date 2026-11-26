
import QtQuick
import QtQuick.Effects

Item {
    id: root

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomRightRadius: radius
    property real bottomLeftRadius: radius

    property real roundingPower: 4.0

    property color color: "transparent"
    property color borderColor: "transparent"
    property real borderWidth: 0
    property real attachedEdge: 0
    property real edgeJoinDepth: 0
    property real wingExtent: 0
    property color sheen: "transparent"

    property bool clipContent: false

    default property alias contentData: contentItem.data

    ShaderEffect {
        id: background

        x: -root.wingExtent
        width: parent.width + 2 * root.wingExtent
        height: parent.height

        property vector2d size: Qt.vector2d(root.width, height)

        property real topLeftRadius: root.topLeftRadius
        property real topRightRadius: root.topRightRadius
        property real bottomRightRadius: root.bottomRightRadius
        property real bottomLeftRadius: root.bottomLeftRadius

        property real roundingPower: root.roundingPower
        property real borderWidth: root.borderWidth
        property real attachedEdge: root.attachedEdge
        property real edgeJoinDepth: root.edgeJoinDepth
        property real wingExtent: root.wingExtent

        property color fillColor: root.color
        property color strokeColor: root.borderColor
        property color sheenColor: root.sheen

        fragmentShader: Qt.resolvedUrl("squircle-wing.frag.qsb")
    }

    Item {
        id: contentItem
        anchors.fill: parent

        // Children are reparented here by the default property, so keep the
        // Rectangle-style names working (`parent.radius`, `parent.color`).
        property real radius: root.radius
        property real topLeftRadius: root.topLeftRadius
        property real topRightRadius: root.topRightRadius
        property real bottomLeftRadius: root.bottomLeftRadius
        property real bottomRightRadius: root.bottomRightRadius
        property color color: root.color
    }

    Loader {
        anchors.fill: parent
        active: root.clipContent
        sourceComponent: Item {
            ShaderEffectSource {
                id: clipSource
                sourceItem: contentItem
                hideSource: root.clipContent
                live: root.clipContent
                recursive: false
                visible: false
            }

            Item {
                id: maskItem
                anchors.fill: parent
                visible: root.clipContent

                ShaderEffect {
                    anchors.fill: parent

                    property vector2d size: Qt.vector2d(width, height)

                    property real topLeftRadius: root.topLeftRadius
                    property real topRightRadius: root.topRightRadius
                    property real bottomRightRadius: root.bottomRightRadius
                    property real bottomLeftRadius: root.bottomLeftRadius

                    property real roundingPower: root.roundingPower
                    property real borderWidth: 0
                    property real attachedEdge: 0
                    property real edgeJoinDepth: 0
                    property real wingExtent: 0

                    property color fillColor: "white"
                    property color strokeColor: "white"
                    property color sheenColor: "transparent"

                    fragmentShader: Qt.resolvedUrl("squircle-wing.frag.qsb")
                }
            }

            ShaderEffectSource {
                id: clipMask
                sourceItem: maskItem
                hideSource: true
                live: root.clipContent
                recursive: false
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: clipSource
                visible: root.clipContent
                maskEnabled: true
                maskSource: clipMask
            }
        }
    }
}
