import "../.."
import QtQuick
import QtMultimedia

Item {
    id: root

    property string path: ""
    property bool mayPlay: false
    property bool loop: false
    property bool failed: false
    property bool hasFrame: false
    property bool finishedReveal: false
    readonly property bool showingVideo: hasFrame && mayPlay && !failed && (loop || !finishedReveal)

    clip: true

    function updatePlayback() {
        if (failed || !path)
            return;
        if (mayPlay && (loop || !finishedReveal))
            player.play();
        else if (loop)
            player.pause();
        else
            player.stop();
    }

    function finishReveal() {
        finishedReveal = true;
        revealTimer.stop();
        releaseTimer.restart();
    }

    onMayPlayChanged: {
        if (!mayPlay) {
            revealTimer.stop();
            releaseTimer.stop();
            finishedReveal = false;
            if (!loop) {
                player.stop();
                hasFrame = false;
            }
        }
        updatePlayback();
    }
    onLoopChanged: {
        revealTimer.stop();
        releaseTimer.stop();
        finishedReveal = false;
        if (mayPlay && !loop && hasFrame)
            revealTimer.restart();
        updatePlayback();
    }

    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        endOfStreamPolicy: VideoOutput.KeepLastFrame
        opacity: root.showingVideo ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Motion.easeOut } }
    }

    Connections {
        target: output.videoSink
        function onVideoFrameChanged() {
            if (!root.mayPlay || root.failed || root.finishedReveal || root.hasFrame)
                return;
            root.hasFrame = true;
            if (!root.loop)
                revealTimer.restart();
        }
    }

    MediaPlayer {
        id: player

        source: Util.fileUrl(root.path)
        videoOutput: output
        activeAudioTrack: -1
        activeSubtitleTrack: -1
        loops: root.loop ? MediaPlayer.Infinite : 1

        onSourceChanged: {
            root.failed = false;
            root.hasFrame = false;
            root.finishedReveal = false;
            revealTimer.stop();
            releaseTimer.stop();
            output.clearOutput();
            Qt.callLater(root.updatePlayback);
        }
        onErrorOccurred: {
            root.failed = true;
            root.hasFrame = false;
            revealTimer.stop();
            releaseTimer.stop();
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia && !root.loop)
                root.finishReveal();
            else if (mediaStatus === MediaPlayer.BufferedMedia && !hasVideo) {
                root.failed = true;
                stop();
            }
        }
    }

    Timer { id: revealTimer; interval: Motion.wallpaperReveal; onTriggered: root.finishReveal() }
    Timer {
        id: releaseTimer
        interval: Motion.slow
        onTriggered: {
            player.stop();
            output.clearOutput();
            root.hasFrame = false;
        }
    }
}
