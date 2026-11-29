pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property int consumers: 0
    readonly property int barCount: 64
    readonly property var silentLevels: new Array(barCount).fill(0)
    property var barLevels: silentLevels

    property string previousFrame: ""

    function registerConsumer() { consumers++; }
    function unregisterConsumer() { consumers = Math.max(0, consumers - 1); }

    Process {
        running: root.consumers > 0
        command: ["python3", Quickshell.shellPath("scripts/cava-spectrum.py")]
        onRunningChanged: if (!running) {
            root.previousFrame = "";
            root.barLevels = root.silentLevels;
        }
        stdout: SplitParser {
            onRead: (line) => {
                if (line === root.previousFrame)
                    return;
                root.previousFrame = line;
                const bars = line.trim().split(";").filter(bar => bar !== "");
                if (bars.length !== root.silentLevels.length)
                    return;
                const levels = bars.map(value => Number(value) / 1000);
                if (levels.every(level => level >= 0 && level <= 1))
                    root.barLevels = levels;
            }
        }
    }
}
