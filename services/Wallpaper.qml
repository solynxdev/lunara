pragma Singleton
import Quickshell
import ".."
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Singleton {
    id: root

    readonly property string dir: Config.wallpaperDir
    property var files: []
    property string current: ""
    property bool scanning: false
    property var pending: []
    property string scanDir: ""
    property var posters: ({})
    property var posterOrder: []
    property var posterJobs: []
    property string posterJob: ""
    property bool videoBackendMissing: false
    readonly property bool videoCurrent: isVideo(current)
    readonly property string paletteSelection: Config.wallpaper || current
    readonly property string palettePath: stillPath(paletteSelection)

    readonly property int index: files.indexOf(current)
    readonly property string currentUrl: stillUrl(current)
    readonly property string currentName: current ? current.split("/").pop() : ""
    readonly property var transitions: [
        ["fade", "Crossfade", 700], ["wipe", "Wipe", 1000], ["circle", "Circle", 1250],
        ["swipe", "Swipe", 1000], ["paint", "Paint", 1650], ["wave", "Wave", 1300],
        ["blinds", "Blinds", 1100], ["clock", "Clock", 1200], ["hex", "Hexagons", 1450],
        ["ink", "Ink", 1800], ["pixels", "Pixel dissolve", 1050],
        ["checkerboard", "Checkerboard", 1000], ["diamond", "Diamond iris", 1100]
    ]

    function transitionIndex(id) {
        if (id === "random")
            return Math.floor(Math.random() * transitions.length);
        return Math.max(0, transitions.findIndex(entry => entry[0] === id));
    }

    function isVideo(path) {
        return /\.(mp4|webm)$/i.test(path || "");
    }

    function stillPath(path) {
        return isVideo(path) ? posters[path] || "" : path || "";
    }

    function stillUrl(path) {
        return Util.fileUrl(stillPath(path));
    }

    function requestPoster(path, priority) {
        if (!isVideo(path) || posters[path] !== undefined || posterJob === path)
            return;
        posterJobs = posterJobs.filter(job => job !== path);
        posterJobs = (priority ? [path].concat(posterJobs) : posterJobs.concat([path])).slice(0, 24);
        startPoster();
    }

    function startPoster() {
        if (posterJob || posterJobs.length === 0)
            return;
        posterJob = posterJobs[0];
        posterJobs = posterJobs.slice(1);
        posterProcess.running = true;
    }

    onCurrentChanged: requestPoster(current, true)

    function rescan() {
        if (scanning)
            return;
        const keep = Object.assign({}, posters);
        for (const path of Object.keys(keep)) {
            if (keep[path] === "")
                delete keep[path];
        }
        posters = keep;
        posterOrder = posterOrder.filter(path => keep[path] !== undefined);
        requestPoster(current, true);
        requestPoster(Config.lockWallpaper, true);
        pending = [];
        scanDir = dir;
        scanning = true;
        Qt.callLater(() => scan.running = true);
    }

    function finishScan() {
        if (scanDir !== dir) {
            scanning = false;
            rescan();
            return;
        }
        const sorted = pending.slice().sort((a, b) => a.toLowerCase().localeCompare(b.toLowerCase()));
        pending = [];
        files = sorted;
        scanning = false;

        if (!current || files.indexOf(current) < 0) {
            if (Config.wallpaper && files.indexOf(Config.wallpaper) >= 0)
                current = Config.wallpaper;
            else if (files.length > 0)
                current = files[0];
            else
                current = "";
        }
    }

    function setPath(path) {
        if (!path)
            return;
        Config.setWallpaper(String(path));
    }

    function next() {
        if (files.length === 0)
            return;
        const at = index < 0 ? 0 : (index + 1) % files.length;
        setPath(files[at]);
    }

    function previous() {
        if (files.length === 0)
            return;
        const at = index < 0 ? files.length - 1 : (index - 1 + files.length) % files.length;
        setPath(files[at]);
    }

    function random() {
        if (files.length === 0)
            return;
        if (files.length === 1) {
            setPath(files[0]);
            return;
        }
        let at = Math.floor(Math.random() * files.length);
        if (at === index)
            at = (at + 1) % files.length;
        setPath(files[at]);
    }

    function refresh() {
        rescan();
    }

    Component.onCompleted: rescan()

    onDirChanged: rescan()

    Connections {
        target: Config
        function onLockWallpaperChanged() {
            root.requestPoster(Config.lockWallpaper, true);
        }
        function onWallpaperChanged() {
            const p = Config.wallpaper;
            if (!p) {
                if (root.files.length > 0 && root.files.indexOf(root.current) < 0)
                    root.current = root.files[0];
                return;
            }
            if (p.endsWith("/"))
                return;
            root.current = p;
        }
    }

    Process {
        id: scan
        command: [
            "find", root.scanDir, "-type", "f", "(",
            "-iname", "*.jpg", "-o",
            "-iname", "*.jpeg", "-o",
            "-iname", "*.png", "-o",
            "-iname", "*.webp", "-o",
            "-iname", "*.avif", "-o",
            "-iname", "*.mp4", "-o",
            "-iname", "*.webm", ")",
            "-print"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                if (line !== "")
                    root.pending.push(line);
            }
        }
        onRunningChanged: {
            if (!running && root.scanning)
                root.finishScan();
        }
    }

    Process {
        id: posterProcess
        command: ["python3", Quickshell.shellPath("scripts/wallpaper-poster.py"), root.posterJob]
        stdout: StdioCollector { id: posterResult }
        onExited: (code) => {
            const next = Object.assign({}, root.posters);
            next[root.posterJob] = code === 0 ? posterResult.text.replace(/\n$/, "") : "";
            const order = root.posterOrder.concat([root.posterJob]);
            if (order.length > 96) {
                const oldest = order.findIndex(path => path !== root.current && path !== Config.lockWallpaper);
                delete next[order.splice(oldest, 1)[0]];
            }
            root.posterOrder = order;
            root.posters = next;
            root.posterJob = "";
            Qt.callLater(root.startPoster);
        }
    }

    Connections {
        target: Hyprland
        enabled: refreshGeometry.running
        function onRawEvent(event) {
            if (/^(openwindow|closewindow|movewindow|workspace|fullscreen|changefloatingmode|configreloaded|monitor|activespecial)/.test(event.name))
                refreshGeometry.restart();
        }
    }

    Timer {
        id: refreshGeometry
        interval: 1500
        repeat: true
        triggeredOnStart: true
        running: root.videoCurrent && !Config.wallpaperReducedMotion && !root.videoBackendMissing
            && !Lock.active && !Ui.wallpaperOpen
        onTriggered: {
            Hyprland.refreshMonitors();
            Hyprland.refreshToplevels();
        }
    }

    Timer {
        interval: Math.max(1, Config.slideshowMinutes) * 60000
        running: Config.slideshowMinutes > 0 && root.files.length > 1 && !Lock.active && !Ui.wallpaperOpen
        repeat: true
        onTriggered: root.next()
    }
}
