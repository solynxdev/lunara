pragma ComponentBehavior: Bound
import "../.."
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

MultiEffect {
    id: root

    property real strength: 0.88

    blurMax: 20
    shadowEnabled: true
    shadowColor: Qt.tint(Theme.m3Primary, Qt.alpha(Theme.m3Tertiary, 0.55))
    shadowOpacity: strength * (Theme.light ? 0.57 : 1)
    shadowBlur: 0.65
    shadowHorizontalOffset: 0
    shadowVerticalOffset: 0

    Shape {
        id: haze

        anchors.fill: parent
        z: -1
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: haze.width * 0.38
                centerY: haze.height * 0.42
                centerRadius: Math.min(haze.width, haze.height) * 0.43
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0; color: Qt.alpha(Theme.m3Primary, root.strength * 0.075) }
                GradientStop { position: 1; color: Qt.alpha(Theme.m3Primary, 0) }
            }
            PathRectangle { width: haze.width; height: haze.height }
        }

        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: haze.width * 0.61
                centerY: haze.height * 0.55
                centerRadius: Math.min(haze.width, haze.height) * 0.40
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0; color: Qt.alpha(Theme.m3Tertiary, root.strength * 0.062) }
                GradientStop { position: 1; color: Qt.alpha(Theme.m3Tertiary, 0) }
            }
            PathRectangle { width: haze.width; height: haze.height }
        }
    }
}
