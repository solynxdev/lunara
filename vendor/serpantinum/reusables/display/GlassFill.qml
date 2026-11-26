import QtQuick
import "../../"

Rectangle {
    property color tintColor: ThemeBackend.base
    property real tintAmount: 0.35
    property real frost: 2.2
    property real rim: 0.45
    property real saturation: 1
    property real thickness: -1
    property real tintStrength: 0.5
    property real shadow: 0
    property real press: 0
    property real pulse: 0
    property bool allowed: true
    property bool forceClear: false
    property bool forceOpaque: false
    property bool followBackdropHover: true
    property Item backdropOverride: null
    property bool active: allowed && ThemeBackend.liquidGlass

    visible: active
    color: Qt.alpha(tintColor, forceOpaque ? 1 : forceClear ? 0.08 : tintAmount)
    antialiasing: true
}
