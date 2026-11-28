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
    property string previewPath: ""
    property string candidate: ""
    property string selectionError: ""
    property bool saveCandidate: false
    property var rejectedStartupPaths: []
    readonly property string configuredPath: Config.wallpaper.endsWith("/") ? "" : Config.wallpaper
    readonly property string visiblePath: previewPath || current
    property bool scanning: false
    property var pending: []
    property string scanDir: ""
    property var posters: ({})
    property var posterOrder: []
    property var posterJobs: []
    property string posterJob: ""
    property bool videoBackendMissing: false
    readonly property bool videoCurrent: isVideo(current)
    readonly property string paletteSelection: visiblePath || configuredPath
    readonly property string palettePath: stillPath(paletteSelection)

    readonly property int index: files.indexOf(current)
    readonly property string currentUrl: stillUrl(current)
    readonly property string visibleUrl: stillUrl(visiblePath)
    readonly property string currentName: current ? current.split("/").pop() : ""
    readonly property var colorGroups: [
        ["red", "Red", "#e55657"], ["orange", "Orange", "#f39749"],
        ["yellow", "Yellow", "#e6cb61"], ["green", "Green", "#79c779"],
        ["blue", "Blue", "#73adf9"], ["purple", "Purple", "#a389eb"],
        ["pink", "Pink", "#e890be"], ["monochrome", "Monochrome", "#b5b6bb"]
    ]
    property var colorsByPath: ({})
    property string indexedColorDir: ""
    property string colorJobDir: ""

    function indexColors() {
        if (!dir || colorIndex.running || indexedColorDir === dir)
            return;
        colorJobDir = dir;
        colorIndex.running = true;
    }

    Process {
        id: colorIndex
        command: ["python3", Quickshell.shellPath("scripts/wallpaper-colors.py"), root.colorJobDir]
        stdout: StdioCollector { id: colorOutput }
        onExited: (code) => {
            if (root.colorJobDir !== root.dir) {
                if (Ui.wallpaperOpen)
                    Qt.callLater(root.indexColors);
                return;
            }
            if (code === 0) {
                try {
                    root.colorsByPath = JSON.parse(colorOutput.text);
                    root.indexedColorDir = root.colorJobDir;
                } catch (error) {
                    console.warn("Unable to read wallpaper colors:", error);
                }
            }
        }
    }

    readonly property var transitions: [
        ["fade", "Crossfade", 700], ["wipe", "Wipe", 1000], ["circle", "Circle", 1250],
        ["swipe", "Swipe", 1000], ["paint", "Paint", 1650], ["wave", "Wave", 1300],
        ["blinds", "Blinds", 1100], ["clock", "Clock", 1200], ["hex", "Hexagons", 1450],
        ["ink", "Ink", 1800], ["pixels", "Pixel dissolve", 1050],
        ["checkerboard", "Checkerboard", 1000], ["diamond", "Diamond iris", 1100]
    ]

    readonly property var transitionPool: enabledTransitions(Config.wallpaperTransitions, Config.wallpaperTransition)
    property var revealJob: ({ url: "", index: -1, seed: 0, screens: [] })
    property real revealProgress: 1
    property var readyScreens: []
    property int lastSweepDirection: -1
    readonly property bool revealRunning: desktopReveal.running
    property bool waitingForPalette: false
    property bool imageWaitExpired: false
    property bool spatialPalette: false
    signal revealStarting(string path)

    function enabledTransitions(selected, legacy) {
        const ids = transitions.map(entry => entry[0]);
        if (selected && typeof selected === "object" && Number.isFinite(selected.length)) {
            const enabled = Array.from(selected);
            return ids.filter(id => enabled.includes(id));
        }
        return legacy === "random" ? ids : [ids.includes(legacy) ? legacy : "fade"];
    }

    function pickTransition(pool) {
        if (!pool.length)
            return -1;
        const choice = pool.length === 1 ? pool[0] : pool[Math.floor(Math.random() * pool.length)];
        return transitions.findIndex(entry => entry[0] === choice);
    }

    function chooseSweep(bounds, outputs, previous) {
        if (outputs.length < 2)
            return { direction: 0, origin: Qt.vector2d(0.5, 0.5) };

        const wide = outputs.some(output => output.x !== outputs[0].x);
        const forward = wide ? 0 : 2;
        const backward = forward + 1;
        const direction = previous === forward ? backward : previous === backward ? forward
            : Math.random() < 0.5 ? forward : backward;
        const first = direction === forward;
        const edge = output => wide ? output.x + (first ? 0 : output.width) : output.y + (first ? 0 : output.height);
        const origin = outputs.reduce((best, output) => (first ? edge(output) < edge(best) : edge(output) > edge(best)) ? output : best);
        const x = origin.x + origin.width * (wide ? (first ? 0.28 : 0.72) : 0.5);
        const y = origin.y + origin.height * (wide ? 0.5 : (first ? 0.28 : 0.72));
        return { direction, origin: Qt.vector2d((x - bounds.x) / Math.max(1, bounds.width),
            (y - bounds.y) / Math.max(1, bounds.height)) };
    }

    function prepareReveal() {
        revealDeadline.stop();
        paletteDeadline.stop();
        imageWaitExpired = false;
        const previousProgress = revealProgress;
        desktopReveal.stop();
        const index = Config.reduceMotion || Config.wallpaperReducedMotion ? -1 : pickTransition(transitionPool);
        const animate = !!visibleUrl && !!revealJob.url && index >= 0;
        readyScreens = [];
        spatialPalette = false;
        waitingForPalette = animate && Config.theme === "matugen";
        revealProgress = animate ? 0 : 1;
        const outputs = animate ? Quickshell.screens.filter(screen => {
            const monitor = Hyprland.monitorFor(screen)?.lastIpcObject;
            return monitor?.dpmsStatus !== false && monitor?.disabled !== true;
        }) : [];
        const bounds = desktopBounds;
        const positions = outputs.map(output => {
            const monitor = Hyprland.monitorFor(output);
            return { x: monitor?.x ?? 0, y: monitor?.y ?? 0, width: output.width, height: output.height };
        });
        const sweep = chooseSweep(bounds, positions, lastSweepDirection);
        if (animate && positions.length > 1 && index > 0 && index !== 6 && index !== 10)
            lastSweepDirection = sweep.direction;
        revealJob = {
            url: visibleUrl, path: stillPath(visiblePath), index, previousProgress, seed: Math.random() * 100,
            screens: outputs.map(screen => screen.name), direction: sweep.direction,
            origin: sweep.origin
        };
        if (animate) {
            revealDeadline.restart();
            if (waitingForPalette)
                paletteDeadline.restart();
        }
    }

    function readyToReveal(job, screen) {
        if (job !== revealJob || revealProgress !== 0 || desktopReveal.running)
            return;
        if (!readyScreens.includes(screen))
            readyScreens = readyScreens.concat(screen);
        tryReveal();
    }

    function palettePrepared(path) {
        if (path !== revealJob.path)
            return;
        waitingForPalette = false;
        paletteDeadline.stop();
        tryReveal();
    }

    function tryReveal() {
        if (!waitingForPalette && (imageWaitExpired || revealJob.screens.every(name => readyScreens.includes(name))))
            startReveal();
    }

    function startReveal() {
        if (revealProgress !== 0 || desktopReveal.running)
            return;
        revealDeadline.stop();
        try {
            revealStarting(revealJob.path || "");
        } finally {
            desktopReveal.start();
        }
    }

    onVisibleUrlChanged: {
        if (visibleUrl || !isVideo(visiblePath))
            prepareReveal();
    }

    Timer {
        id: revealDeadline
        interval: 850
        onTriggered: {
            root.imageWaitExpired = true;
            root.tryReveal();
        }
    }

    Timer {
        id: paletteDeadline
        interval: 6500
        onTriggered: root.palettePrepared(root.revealJob.path)
    }

    NumberAnimation {
        id: desktopReveal
        target: root
        property: "revealProgress"
        from: 0
        to: 1
        duration: root.transitions[root.revealJob.index]?.[2] || Motion.wallpaper
        easing.type: root.revealJob.index > 0 ? Easing.InOutCubic : Motion.easeOut
        onFinished: root.spatialPalette = false
    }

    readonly property var desktopOutputs: {
        const outputs = [];
        for (const screen of Quickshell.screens) {
            const monitor = Hyprland.monitorFor(screen);
            if (!monitor || monitor.lastIpcObject?.disabled
                    || (monitor.lastIpcObject?.mirrorOf && monitor.lastIpcObject.mirrorOf !== "none"))
                continue;
            outputs.push({ name: screen.name, x: monitor.x, y: monitor.y, width: screen.width, height: screen.height });
        }
        return outputs;
    }

    readonly property rect desktopBounds: {
        if (desktopOutputs.length === 0)
            return Qt.rect(0, 0, 0, 0);
        const left = Math.min(...desktopOutputs.map(output => output.x));
        const top = Math.min(...desktopOutputs.map(output => output.y));
        const right = Math.max(...desktopOutputs.map(output => output.x + output.width));
        const bottom = Math.max(...desktopOutputs.map(output => output.y + output.height));
        return Qt.rect(left, top, right - left, bottom - top);
    }

    function visibleWidgetOrigin(x, y, width, height) {
        const bounds = desktopBounds;
        const gripX = Math.min(Theme.spaceLarge, width);
        const gripY = Math.min(Theme.spaceLarge, height);
        let nearest = Qt.point(x, y);
        let distance = Infinity;
        for (const output of desktopOutputs) {
            const left = output.x - bounds.x;
            const top = output.y - bounds.y;
            const nextX = Util.clamp(x, Math.max(0, left + gripX - width),
                Math.max(0, Math.min(bounds.width - width, left + output.width - gripX)));
            const nextY = Util.clamp(y, Math.max(0, top + gripY - height),
                Math.max(0, Math.min(bounds.height - height, top + output.height - gripY)));
            const change = (x - nextX) ** 2 + (y - nextY) ** 2;
            if (change < distance) {
                nearest = Qt.point(nextX, nextY);
                distance = change;
            }
        }
        return nearest;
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

    function requestPoster(path, priority, revalidate) {
        if (!isVideo(path) || (!revalidate && posters[path] !== undefined) || posterJob === path)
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

        if (!current && !candidate)
            selectPath([configuredPath, ...files].find(path => path && !rejectedStartupPaths.includes(path)), false);
    }

    function preview(path) {
        const target = path || "";
        if (target === visiblePath)
            return;
        requestPoster(target, true);
        previewPath = target === current ? "" : target;
    }

    function selectPath(path, save) {
        const target = Config.expand(String(path || ""));
        candidate = "";
        selectionError = "";
        if (!target)
            return;
        if (target === current) {
            previewPath = "";
            if (save && target !== configuredPath)
                Config.setWallpaper(target);
            return;
        }
        saveCandidate = save;
        candidate = target;
        if (isVideo(target))
            requestPoster(target, true, true);
    }

    function finishSelection(path, ready) {
        if (candidate !== path)
            return;
        const persist = saveCandidate;
        candidate = "";
        if (!ready) {
            previewPath = "";
            selectionError = "Could not open " + path.split("/").pop();
            if (persist && !Ui.wallpaperOpen)
                Ui.showToast(selectionError);
            if (!persist && !current) {
                rejectedStartupPaths = rejectedStartupPaths.concat([path]);
                const fallback = files.find(item => !rejectedStartupPaths.includes(item));
                if (fallback)
                    Qt.callLater(() => { if (!root.candidate && !root.current) root.selectPath(fallback, false); });
            }
            return;
        }
        current = path;
        if (persist && path !== configuredPath)
            Config.setWallpaper(path);
        previewPath = "";
    }

    function setPath(path) {
        selectPath(path, true);
    }

    Image {
        id: validator
        source: root.candidate && !root.isVideo(root.candidate) ? Util.fileUrl(root.candidate) : ""
        visible: false
        asynchronous: true
        cache: false
        sourceSize: Qt.size(128, 128)
        onStatusChanged: {
            if (status === Image.Ready || status === Image.Error) {
                const selected = root.candidate;
                const ready = status === Image.Ready;
                Qt.callLater(() => {
                    if (source.toString() === Util.fileUrl(selected).toString())
                        root.finishSelection(selected, ready);
                });
            }
        }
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
        indexedColorDir = "";
        rescan();
        if (Ui.wallpaperOpen)
            indexColors();
    }

    Component.onCompleted: {
        selectPath(configuredPath, false);
        rescan();
    }

    onDirChanged: {
        indexedColorDir = "";
        colorsByPath = {};
        rescan();
        if (Ui.wallpaperOpen)
            indexColors();
    }

    Connections {
        target: Config
        function onThemeChanged() {
            if (Config.theme !== "matugen" && root.waitingForPalette)
                root.palettePrepared(root.revealJob.path);
        }
        function onLockWallpaperChanged() {
            root.requestPoster(Config.lockWallpaper, true);
        }
        function onWallpaperChanged() {
            const path = root.configuredPath || root.files[0] || "";
            if (path !== root.current)
                root.selectPath(path, false);
        }
    }

    Process {
        id: scan
        command: ["python3", Quickshell.shellPath("scripts/wallpaper-colors.py"), "--list", root.scanDir]
        stdout: StdioCollector { id: scanOutput }
        onExited: (code) => {
            try {
                root.pending = code === 0 ? JSON.parse(scanOutput.text) : [];
            } catch (error) {
                root.pending = [];
            }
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
            const completed = root.posterJob;
            root.posterJob = "";
            root.finishSelection(completed, !!next[completed]);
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
