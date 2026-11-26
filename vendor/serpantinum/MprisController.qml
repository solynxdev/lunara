pragma Singleton
import Quickshell
import Quickshell.Services.Mpris
import QtQuick

Singleton {
    id: root

    readonly property var activePlayer: Mpris.players.values.find(player => player.isPlaying)
        || Mpris.players.values[0] || null
    readonly property bool isPlaying: !!activePlayer?.isPlaying
    readonly property string artUrl: activePlayer?.trackArtUrl || ""
    readonly property string trackTitle: activePlayer?.trackTitle || ""
    readonly property string trackArtist: activePlayer?.trackArtist || ""
    readonly property color dominantColor: ThemeBackend.surface1
    readonly property color backgroundColor: ThemeBackend.surface0
    readonly property color primaryColor: ThemeBackend.primary
    property real livePosition: 0

    function samplePosition() { livePosition = activePlayer?.position || 0; }
    onActivePlayerChanged: samplePosition()
    onTrackTitleChanged: samplePosition()

    Connections {
        target: root.activePlayer
        ignoreUnknownSignals: true
        function onPositionChanged() { root.samplePosition(); }
    }

    Timer {
        interval: 250
        repeat: true
        running: root.isPlaying
        onTriggered: root.samplePosition()
    }
}
