pragma Singleton
import Quickshell
import QtQuick
import "../.." as Lunara

Singleton {
    id: root

    readonly property real ramPercent: Lunara.CanvasData.memoryUsed < 0 ? NaN : Lunara.CanvasData.memoryUsed
    readonly property real ramGb: Lunara.CanvasData.memoryGiB
    readonly property real cpu: Lunara.CanvasData.cpuUsed
    readonly property real gpu: Lunara.CanvasData.gpuUsed
    readonly property real temp: Lunara.CanvasData.cpuTemperature
    readonly property real diskPercent: Lunara.CanvasData.diskUsed
    readonly property real diskGb: Lunara.CanvasData.diskGiB
    readonly property real diskTotalGb: Lunara.CanvasData.diskTotalGiB
    property var tracks: ({})

    function formatTemperature(celsius) {
        return Lunara.Util.formatTemperature(celsius);
    }

    function subscribe() { Lunara.CanvasData.detailedDemand++; }
    function unsubscribe() { Lunara.CanvasData.detailedDemand = Math.max(0, Lunara.CanvasData.detailedDemand - 1); }

    function historyFor(interval) { return tracks[interval] || null; }

    function acquireHistory(interval) {
        const track = tracks[interval] || { count: 0, at: 0, cpu: [], gpu: [], ramPercent: [], ramGb: [], temp: [] };
        tracks = Object.assign({}, tracks, { [interval]: Object.assign({}, track, { count: track.count + 1 }) });
        subscribe();
    }

    function releaseHistory(interval) {
        const track = tracks[interval];
        if (!track)
            return;
        const next = Object.assign({}, tracks);
        if (track.count > 1)
            next[interval] = Object.assign({}, track, { count: track.count - 1 });
        else
            delete next[interval];
        tracks = next;
        unsubscribe();
    }

    Timer {
        interval: 1000
        repeat: true
        running: Object.keys(root.tracks).length > 0
        onTriggered: {
            const tracks = Object.assign({}, root.tracks);
            const samples = { cpu: root.cpu, gpu: root.gpu, ramPercent: root.ramPercent, ramGb: root.ramGb, temp: root.temp };
            const now = Date.now();
            for (const key of Object.keys(tracks)) {
                const track = tracks[key];
                if (now - track.at < Number(key) * 1000 - 100)
                    continue;
                const updated = Object.assign({}, track, { at: now });
                for (const field of Object.keys(samples)) {
                    if (Number.isFinite(samples[field]))
                        updated[field] = track[field].slice(-63).concat(samples[field]);
                }
                tracks[key] = updated;
            }
            root.tracks = tracks;
        }
    }
}
