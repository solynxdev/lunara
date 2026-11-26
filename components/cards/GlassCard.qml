import "../.."

Squircle {
    property bool elevated: false

    radius: elevated ? Theme.radiusPanel : Theme.radiusCard
    color: elevated ? Theme.glassShell : Theme.glassPanel
    sheen: elevated ? Theme.glassLight : "transparent"
    borderWidth: elevated ? 1 : 0
    borderColor: elevated ? Theme.shadowEdge : Theme.glassBorder
}
