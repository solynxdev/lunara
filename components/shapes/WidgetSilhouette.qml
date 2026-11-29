import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    required property string kind
    required property color fill
    property color outline: "transparent"
    readonly property string pathData: contours[kind] || contours.calendar

    readonly property var contours: ({
        dateWidget: "M 0 51 C 0 21 10 3 24 3 L 77 3 C 94 3 100 20 100 42 C 100 77 90 97 73 97 L 21 97 C 7 97 0 80 0 51 Z",
        calendar: "M 11 0 L 86 0 Q 100 0 100 14 L 100 88 Q 100 100 88 100 L 12 100 Q 0 100 0 88 L 0 11 Q 0 0 11 0 Z",
        mediaWidget: "M 0 52 C 0 24 6 15 15 14 C 24 13 28 2 39 2 L 84 2 C 94 2 100 17 100 41 L 100 62 C 100 86 92 98 82 98 L 21 98 C 6 98 0 79 0 52 Z",
        weather: "M 0 58 C 0 37 5 28 12 27 C 14 9 21 2 30 2 C 37 2 40 12 49 12 C 58 12 62 3 72 3 C 81 3 87 13 89 29 C 97 33 100 45 100 61 C 100 84 94 97 82 97 L 18 97 C 6 97 0 82 0 58 Z",
        notifications: "M 0 50 C 0 24 7 2 20 2 C 31 2 36 15 46 15 L 85 6 C 94 4 100 19 100 43 L 100 60 C 100 80 94 91 85 93 L 23 98 C 9 98 0 80 0 50 Z",
        resources: "M 0 33 C 0 12 6 3 17 3 L 86 3 C 96 3 100 15 100 36 L 100 60 C 100 85 92 98 77 98 L 22 98 C 8 98 0 85 0 65 Z",
        badge: "M 50 2 C 64 2 69 12 80 16 C 94 21 97 33 96 45 C 96 55 101 65 92 77 C 85 88 75 94 64 94 C 52 94 44 101 32 96 C 20 91 17 82 10 74 C 2 65 -1 52 5 41 C 11 31 11 21 23 14 C 32 9 39 2 50 2 Z"
    })

    preferredRendererType: Shape.CurveRenderer

    transform: Scale {
        xScale: root.width / 100
        yScale: root.height / 100
    }

    ShapePath {
        fillColor: root.fill
        strokeColor: root.outline
        strokeWidth: 1.15
        joinStyle: ShapePath.RoundJoin

        PathSvg { path: root.pathData }
    }
}
