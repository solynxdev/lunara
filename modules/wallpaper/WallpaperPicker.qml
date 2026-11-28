import Quickshell
import "../.."
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

OverlayWindow {
    id: root

    open: Ui.wallpaperOpen
    screenHint: Ui.requestScreen
    fullBleed: true
    fadeOnOpen: false
    fadeOnClose: false
    closingDuration: Motion.slower
    closingCurve: shellEditor ? Motion.quickOut : Motion.quickIn
    fullBleedColor: lockEditor ? Theme.base : "transparent"
    inputSuspended: Ui.launcherOpen
    modalKeyboard: !root.liveDesktop
    mask: Region {
        item: root.acceptsInput && !root.liveDesktop ? root.inputSurface : null
        Region { item: root.acceptsInput && root.liveDesktop ? header : null }
        Region { item: root.acceptsInput && root.liveDesktop && inspector.enabled ? inspector : null }
    }
    BackgroundEffect.blurRegion: Config.blurSurfaces && !root.liveDesktop ? toolsBlur : null
    Region {
        id: toolsBlur
        Region { item: root.open ? header : null; radius: Math.round(header.radius) }
        Region { item: root.open && inspector.visible ? inspector : null; radius: Math.round(inspector.radius) }
    }
    dismiss: () => { if (!root.saving) Ui.closeWallpaper(); }
    cardWidth: lockedScreen?.width || width
    cardHeight: lockedScreen?.height || height
    cardRadius: 0
    scrimColor: "transparent"
    shellLayer: Ui.launcherFor(windowOutput) ? WlrLayer.Top : WlrLayer.Overlay

    property string section: "background"
    property string selection: ""
    property bool saving: false
    property int editorGeneration: 0
    property string saveError: ""
    property string lockCandidate: ""
    property string lockSelectionError: ""
    property bool toolsOnLeft: false
    readonly property string windowOutput: lockedScreen?.name || ""
    readonly property var previewOutput: Quickshell.screens.find(output => output.name === editSession.screenName)
    readonly property real previewWidth: Math.max(1, previewOutput?.width || canvas.width)
    readonly property real previewHeight: Math.max(1, previewOutput?.height || canvas.height)
    readonly property bool shellEditor: SurfaceLayout.isSurface(editSession.scene)
    readonly property bool liveDesktop: !lockEditor && section === "objects" && editSession.scene === "desktop"
    readonly property bool lockEditor: editSession.scene === "lock"
    readonly property bool inspectorOpen: lockEditor || shellEditor || section === "objects"
    property real inspectorProgress: inspectorOpen ? 1 : 0
    Behavior on inspectorProgress {
        NumberAnimation {
            duration: Motion.overlay
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.quickOut
        }
    }
    readonly property bool showReel: !shellEditor && ((!lockEditor && !liveDesktop) || (lockEditor && (section === "background"
        && editSession.value("lockBackground") === "custom")))
    readonly property string initialImage: lockEditor
        ? (editSession.value("lockWallpaper") || Wallpaper.current)
        : Wallpaper.current

    CanvasEditSession {
        id: editSession
        onSpanningChanged: root.selection = ""
        onScreenNameChanged: {
            if (!spanning)
                root.selection = scene === "lock" ? "clock" : "";
            if (root.liveDesktop || root.shellEditor) {
                const output = Quickshell.screens.find(screen => screen.name === screenName);
                if (output) {
                    root.lockedScreen = output;
                    Ui.requestScreen = screenName;
                    if (spanning)
                        root.syncDesktopSelection();
                }
            }
        }
    }

    Binding {
        target: Ui
        property: "desktopEditor"
        value: root.open && root.liveDesktop ? editSession : null
    }

    Binding {
        target: Ui
        property: "wallpaperMotionScreen"
        value: root.phase !== "closed" ? root.windowOutput : ""
    }

    Binding {
        target: Ui
        property: "wallpaperStageScreen"
        value: root.phase !== "closed" && (root.shellEditor || root.wallpaperBrowsing)
            ? root.windowOutput : ""
    }

    Binding {
        target: Ui
        property: "wallpaperPreviewPaused"
        value: root.open && root.wallpaperBrowsing && root.previewPaused
    }

    function syncDesktopSelection() {
        if (root.liveDesktop) {
            Ui.desktopSelection = root.selection;
            const widget = CanvasLayout.definition(root.selection);
            if (widget) {
                const state = CanvasLayout.state("desktop", root.selection, editSession.draft, editSession.layoutOutput);
                const x = widget.x + state.x;
                const area = editSession.spanning ? editSession.outputPlacement() : Qt.rect(0, 0, 1, 1);
                const local = (x - area.x) / Math.max(0.001, area.width);
                if (local > 0.68 || local < 0.22)
                    root.toolsOnLeft = local > 0.68;
            }
        }
    }

    onSelectionChanged: syncDesktopSelection()
    onLiveDesktopChanged: syncDesktopSelection()
    Connections {
        target: Ui
        function onDesktopWidgetChosen(id) { if (root.acceptsInput && root.liveDesktop) root.selection = id; }
    }

    readonly property int selectedIndex: results.indexOf(selectedPath)
    property string selectedPath: ""
    property bool previewPaused: false
    property string search: ""
    property string mediaFilter: "static"
    property bool optionsOpen: false
    readonly property bool canSnap: root.inspectorOpen && !SurfaceLayout.isStrip(editSession.scene)
    readonly property var transitionPool: Wallpaper.enabledTransitions(editSession.value("wallpaperTransitions"),
        Config.wallpaperTransition)
    readonly property bool browsing: showReel && section === "background"
    readonly property bool wallpaperBrowsing: browsing && !lockEditor
    readonly property bool transactional: lockEditor || shellEditor || liveDesktop
    readonly property bool reelKeys: acceptsInput && browsing && !searchBox.activeFocus && !optionsOpen
    property string colorFilter: ""
    property var displayColors: ({})
    readonly property var colorRanks: {
        const ranks = {};
        Wallpaper.colorGroups.forEach((group, index) => ranks[group[0]] = index);
        return ranks;
    }
    property var heldResults: null
    readonly property var results: heldResults || filteredResults
    readonly property var filteredResults: {
        const query = search.trim().toLowerCase().split(/\s+/).filter(term => term);
        return Wallpaper.files.filter(path => (Wallpaper.isVideo(path) === (!lockEditor && mediaFilter === "live"))
            && (!colorFilter || displayColors[path] === colorFilter)
            && query.every(term => path.split("/").pop().toLowerCase().includes(term)))
            .sort((a, b) => (colorRanks[displayColors[a]] ?? 99) - (colorRanks[displayColors[b]] ?? 99));
    }

    Timer {
        id: colorPublish
        interval: Motion.normal
        onTriggered: {
            if (root.open && !root.dragTracking)
                root.displayColors = Wallpaper.colorsByPath;
        }
    }

    onDragTrackingChanged: if (!dragTracking && displayColors !== Wallpaper.colorsByPath) colorPublish.restart()

    readonly property bool videoSelected: Wallpaper.isVideo(selectedPath)
    readonly property bool showMotionControls: open && !lockEditor && section === "background" && videoSelected
    readonly property bool reducedMotion: Config.reduceMotion || editSession.value("wallpaperReducedMotion")
    property real dragCenter: 0
    property real dragVelocity: 0
    property double dragSampleAt: 0
    property real dragOrigin: 0
    property bool dragTracking: false
    property bool dragCanceled: false
    readonly property real dragStep: Math.max(1, reelArc.step)
    readonly property int releaseIndex: root.results.length > 0
        ? Util.clamp(Math.round(dragCenter), 0, root.results.length - 1) : -1
    readonly property bool canApply: transactional && editSession.dirty && !editSession.gestureStart && !lockCandidate
    property bool thumbnailsReady: false

    SystemClock {
        id: islandClock
        enabled: root.phase !== "closed" && Config.showClock
        precision: Config.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    Timer {
        id: prepareThumbnails
        interval: Motion.contentIn
        onTriggered: {
            root.thumbnailsReady = true;
            if (root.open && root.browsing && root.mediaFilter === "live")
                root.prefetchPosters();
        }
    }

    Timer {
        id: prepareColors
        interval: Motion.slower
        onTriggered: if (root.open) Wallpaper.indexColors()
    }

    Timer {
        id: dragPreview
        interval: Motion.instant
        onTriggered: {
            if (root.open && root.wallpaperBrowsing && root.dragTracking && !root.dragCanceled && root.releaseIndex >= 0)
                Wallpaper.preview(root.results[root.releaseIndex]);
        }
    }

    onReleaseIndexChanged: {
        if (wallpaperBrowsing && dragTracking && !dragCanceled)
            dragPreview.restart();
    }

    function clearPreview() {
        dragPreview.stop();
        if (Wallpaper.previewPath)
            Wallpaper.previewPath = "";
    }

    function stepSelection(direction) {
        const index = selectedIndex < 0 ? (direction < 0 ? results.length - 1 : 0) : selectedIndex + direction;
        select(index);
    }

    function select(index) {
        if (root.results.length === 0)
            return;
        const path = root.results[Util.clamp(index, 0, root.results.length - 1)];
        if (lockEditor) {
            lockSelectionError = "";
            lockCandidate = path;
        } else {
            dragPreview.stop();
            Wallpaper.setPath(path);
            syncSelection();
        }
    }

    Image {
        id: lockImageValidator
        visible: false
        asynchronous: true
        cache: false
        sourceSize: Qt.size(128, 128)
        source: Util.fileUrl(root.lockCandidate)
        onStatusChanged: {
            if (status !== Image.Ready && status !== Image.Error)
                return;
            const path = root.lockCandidate;
            const ready = status === Image.Ready;
            Qt.callLater(() => {
                if (!root.open || !path || path !== root.lockCandidate)
                    return;
                if (ready) {
                    root.selectedPath = path;
                    editSession.change("lockWallpaper", path);
                } else {
                    root.lockSelectionError = "Could not open " + path.split("/").pop();
                }
                root.lockCandidate = "";
            });
        }
    }

    function syncSelection() {
        selectedPath = !lockEditor && Wallpaper.candidate ? Wallpaper.candidate : initialImage;
        if (open && thumbnailsReady && browsing && mediaFilter === "live")
            prefetchPosters();
    }

    function prefetchPosters() {
        const center = Math.max(0, selectedIndex);
        for (let index = Math.max(0, center - reelArc.visibleEachSide);
                index < Math.min(results.length, center + reelArc.visibleEachSide + 1); index++)
            Wallpaper.requestPoster(results[index], false);
    }

    onInitialImageChanged: if (open) syncSelection()
    onResultsChanged: {
        dragCanceled = dragTracking;
        dragCenter = reelArc.center;
        if (open) {
            syncSelection();
            if (!Wallpaper.candidate)
                Qt.callLater(() => reelArc.startAt(reelArc.restingCenter));

        }
    }
    onSelectedPathChanged: {
        previewPaused = false;
        if (open)
            Wallpaper.requestPoster(selectedPath, true);
    }
    onSectionChanged: {
        optionsOpen = false;
        if (section !== "background")
            clearPreview();
    }

    Connections {
        target: root
        function onOpenChanged() {
            if (!root.open)
                root.clearPreview();
        }
    }

    function apply() {
        if (!canApply || saving)
            return;
        canvas.forceActiveFocus();
        saving = true;
        saveError = "";
        const generation = editorGeneration;
        editSession.apply(ok => {
            if (generation !== editorGeneration || !root.open)
                return;
            root.saving = false;
            if (ok)
                Ui.closeWallpaper();
            else
                root.saveError = "Could not save the layout. Your edits are still here.";
        });
    }

    onDidOpen: {
        editorGeneration++;
        saving = false;
        saveError = "";
        lockCandidate = "";
        lockSelectionError = "";
        editSession.begin(Ui.editorScene, root.windowOutput, Ui.editorSpanning);
        section = Ui.editorStart;
        search = "";
        colorFilter = "";
        displayColors = Wallpaper.colorsByPath;
        thumbnailsReady = false;
        prepareThumbnails.restart();
        prepareColors.restart();
        toolsOnLeft = false;
        mediaFilter = !lockEditor && Wallpaper.isVideo(initialImage) ? "live" : "static";
        optionsOpen = false;
        selection = Ui.editorSelection || (lockEditor ? "clock" : "");
        dragCenter = reelArc.center;
        previewPaused = false;
        syncSelection();
    }

    Connections {
        target: Wallpaper
        function onCandidateChanged() { if (root.open && !root.lockEditor) root.syncSelection(); }
        function onColorsByPathChanged() {
            if (root.open && !root.dragTracking)
                colorPublish.restart();
        }
        function onFilesChanged() {
            if (root.open)
                root.syncSelection();
        }
    }

    Shortcut { sequence: "Left"; enabled: root.reelKeys; onActivated: root.stepSelection(-1) }
    Shortcut { sequence: "Right"; enabled: root.reelKeys; onActivated: root.stepSelection(1) }
    Shortcut { sequence: "Home"; enabled: root.reelKeys; onActivated: root.select(0) }
    Shortcut { sequence: "End"; enabled: root.reelKeys; onActivated: root.select(root.results.length - 1) }
    Shortcut { sequence: "Return"; enabled: root.reelKeys && root.wallpaperBrowsing; onActivated: Ui.closeWallpaper() }
    Shortcut { sequence: "Ctrl+Return"; enabled: root.acceptsInput && root.transactional; onActivated: root.apply() }
    Shortcut { sequence: "Ctrl+Z"; enabled: root.acceptsInput && root.transactional; onActivated: editSession.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; enabled: root.acceptsInput && root.transactional; onActivated: editSession.redo() }

    component ToolbarSection: Item {
        required property bool shown
        required property real naturalHeight
        property real presence: shown ? 1 : 0
        Layout.fillWidth: true
        Layout.preferredHeight: (naturalHeight + Theme.gap) * presence
        clip: true
        visible: shown || presence > 0
        enabled: shown
        opacity: presence

        Behavior on presence {
            NumberAnimation {
                duration: Motion.overlay
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.quickOut
            }
        }
    }

    Item {
        id: canvas
        anchors.fill: parent

        Text {
            anchors.centerIn: parent
            z: 2
            visible: root.browsing && root.results.length === 0
            text: Wallpaper.scanning ? "Loading wallpapers…" : "No wallpapers found"
            color: Theme.m3OnSurface
            font.family: Theme.font
            font.pixelSize: Theme.titleSize
        }

        Rectangle {
            anchors.fill: parent
            z: 2
            visible: root.lockEditor
            color: Theme.overlay
        }

        Item {
            id: previewSpace
            z: 3
            visible: root.inspectorOpen && !root.liveDesktop
            anchors {
                left: parent.left
                right: inspector.left
                top: header.bottom
                bottom: parent.bottom
                margins: Theme.spaceLarge
                bottomMargin: root.showReel && root.results.length > 0
                    ? reel.height + 2 * Theme.spaceLarge : Theme.spaceLarge
            }

            readonly property real fit: Math.max(0.01, Math.min(width / root.previewWidth, height / root.previewHeight))

            readonly property bool dashboard: editSession.scene === "dashboard"
            readonly property size preferredFrame: dashboard
                ? SurfaceLayout.dashboardSize(editSession.screenName, editSession.draft)
                : SurfaceLayout.stripSize(editSession.scene, editSession.screenName, editSession.draft)
            readonly property size shellFrame: Qt.size(
                Math.max(1, Math.min(preferredFrame.width, root.previewWidth - 48) - (dashboard ? 2 : 0)),
                Math.max(1, Math.min(preferredFrame.height, root.previewHeight - 24) - (dashboard ? 2 : 0)))
            readonly property real zoom: Math.max(0.01, Math.min(width / shellFrame.width,
                height / shellFrame.height, dashboard ? 1 : 2))

            readonly property size edgeFrame: {
                const scene = editSession.scene;
                const output = editSession.screenName;
                if (dashboard) {
                    const size = SurfaceLayout.dashboardSize(output);
                    return Qt.size(Math.min(size.width, root.previewWidth - 48),
                        Math.min(size.height, root.previewHeight - 24));
                }
                if (SurfaceLayout.custom(scene, output)) {
                    const size = SurfaceLayout.stripSize(scene, output);
                    return Qt.size(Math.min(size.width, root.previewWidth - 2 * Theme.spaceMedium), size.height);
                }
                return scene === "expanded" ? Qt.size(392, Theme.barHeight + 2) : Qt.size(164, Theme.barHeight);
            }

            Loader {
                id: surfacePreview
                x: (previewSpace.width - width) / 2
                    + travel * (root.previewWidth / 2 - previewSpace.x - previewSpace.width / 2)
                y: (previewSpace.height - height) / 2
                    + travel * (edgeCenterY - previewSpace.y - previewSpace.height / 2)
                width: root.shellEditor ? previewSpace.shellFrame.width * previewSpace.zoom : root.previewWidth * previewSpace.fit
                height: root.shellEditor ? previewSpace.shellFrame.height * previewSpace.zoom : root.previewHeight * previewSpace.fit
                active: root.shellEditor ? root.phase !== "closed" : root.open && root.lockEditor
                enabled: !root.shellEditor || (root.open && root.progress >= 0.86)
                sourceComponent: root.shellEditor ? shellPreview : lockPreview

                readonly property real travel: root.shellEditor && !Config.reduceMotion ? 1 - root.progress : 0
                readonly property real inset: Config.barFloating ? 0 : Config.barMargin
                readonly property real edgeCenterY: header.bottomEdge
                    ? canvas.height - inset - previewSpace.edgeFrame.height / 2
                    : inset + previewSpace.edgeFrame.height / 2
                transform: Scale {
                    origin.x: surfacePreview.width / 2
                    origin.y: surfacePreview.height / 2
                    xScale: 1 + surfacePreview.travel * (previewSpace.edgeFrame.width / Math.max(1, surfacePreview.width) - 1)
                    yScale: 1 + surfacePreview.travel * (previewSpace.edgeFrame.height / Math.max(1, surfacePreview.height) - 1)
                }
            }
        }

        Component {
            id: shellPreview
            GlassCard {
                elevated: true
                radius: previewSpace.dashboard ? Theme.radiusPanel * previewSpace.zoom : height / 2
                color: Theme.glassShell
                readonly property real attachment: Config.barFloating
                    ? 1 - Motion.reveal(1 - surfacePreview.travel, 0, 0.25) : 0
                attachedEdge: (header.bottomEdge ? -1 : 1) * attachment
                wingExtent: Theme.spaceMedium * attachment * attachment
                edgeJoinDepth: Math.max(1, wingExtent - 0.5)
                topLeftRadius: header.bottomEdge ? radius : radius * (1 - attachment)
                topRightRadius: topLeftRadius
                bottomLeftRadius: header.bottomEdge ? radius * (1 - attachment) : radius
                bottomRightRadius: bottomLeftRadius

                Loader {
                    anchors.centerIn: parent
                    width: previewSpace.shellFrame.width
                    height: previewSpace.shellFrame.height
                    scale: previewSpace.zoom
                    sourceComponent: previewSpace.dashboard ? dashboardEditor : stripEditor
                }
            }
        }

        Component {
            id: dashboardEditor
            IslandDashboard {
                screenName: editSession.screenName
                editor: editSession
                selection: root.selection
                onChosen: id => root.selection = id
            }
        }

        Component {
            id: stripEditor
            IslandStrip {
                scene: editSession.scene
                screenName: editSession.screenName
                editor: editSession
                selection: root.selection
                onChosen: id => root.selection = id
            }
        }

        Component {
            id: lockPreview
            Squircle {
                radius: Theme.radiusPanel
                borderWidth: 1
                borderColor: Theme.glassBorder
                clipContent: true

                LockView {
                    x: 1
                    y: 1
                    width: root.previewWidth
                    height: root.previewHeight
                    scale: Math.max(0.01, previewSpace.fit - 2 / Math.min(width, height))
                    transformOrigin: Item.TopLeft
                    widgetRenderScale: scale
                    screenName: editSession.screenName
                    interactive: false
                    editing: root.section === "objects"
                    editor: editSession
                    selection: root.selection
                    onChosen: (id) => root.selection = id
                }
            }
        }

        Item {
            anchors.fill: parent
            z: 3

            DragHandler {
                id: drag
                target: null
                enabled: root.browsing && !root.optionsOpen && root.results.length > 0
                yAxis.enabled: false
                onActiveChanged: {
                    if (active) {
                        root.heldResults = root.results;
                        root.dragVelocity = 0;
                        root.dragSampleAt = 0;
                        root.dragCanceled = false;
                        root.dragOrigin = reelArc.center;
                        root.dragCenter = root.dragOrigin;
                        root.dragTracking = true;
                    } else {
                        const destination = root.releaseIndex;
                        Qt.callLater(() => {
                            if (active)
                                return;
                            const velocity = !root.dragCanceled && Date.now() - root.dragSampleAt < Motion.velocityTimeout
                                ? root.dragVelocity / root.dragStep : 0;
                            if (root.open && root.browsing && !root.dragCanceled && destination >= 0)
                                root.select(destination);
                            else
                                root.clearPreview();
                            const delta = destination - root.dragCenter;
                            const limit = Math.min(8, Math.abs(delta) * 2 * Math.PI / Motion.gestureResponse);
                            root.dragTracking = false;
                            const held = root.heldResults;
                            if (held !== null && held.length === root.filteredResults.length
                                    && held.every((item, index) => item === root.filteredResults[index]))
                                root.heldResults = null;
                            else
                                Qt.callLater(() => { if (!root.dragTracking) root.heldResults = null; });
                            reelArc.carryVelocity(delta * velocity > 0 ? Util.clamp(velocity, -limit, limit) : 0);
                        });
                    }
                }
                onCanceled: root.dragCanceled = true
                onActiveTranslationChanged: {
                    if (!active)
                        return;
                    root.dragVelocity = -centroid.velocity.x;
                    root.dragSampleAt = Date.now();
                    const slot = root.dragOrigin - activeTranslation.x / root.dragStep;
                    const bounded = Util.clamp(slot, 0, root.results.length - 1);
                    root.dragCenter = bounded + Motion.rubberBand(slot - bounded, 0.55);
                }
            }

            WheelHandler {
                enabled: drag.enabled
                onWheel: (event) => {
                    const delta = event.angleDelta.x || event.angleDelta.y;
                    if (delta)
                        root.stepSelection(delta > 0 ? -1 : 1);
                }
            }

            GlassCard {
                elevated: true
                id: reel
                x: root.inspectorOpen ? previewSpace.x + (previewSpace.width - width) / 2 : (parent.width - width) / 2
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spaceLarge
                width: Math.max(1, Math.min(root.inspectorOpen ? previewSpace.width : parent.width - 2 * Theme.spaceLarge, 856))
                height: Theme.spaceXLarge * 3 + Theme.spaceLarge
                radius: Theme.radiusXl
                visible: root.showReel && root.results.length > 0
                opacity: Motion.reveal(root.progress, 0.15, 0.85)
                Behavior on x {
                    NumberAnimation {
                        duration: Motion.overlay
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.quickOut
                    }
                }
                transform: TrackedStretch {
                    subject: reel
                    offset: Qt.point(0, Theme.spaceMedium * (1 - root.progress))
                    amount: Motion.panelStretch
                    fullSpeed: Motion.controlStretchSpeed / 3
                }

                ArcSelector {
                    id: reelArc
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Theme.spaceMedium
                    width: parent.width - 2 * Theme.spaceLarge
                    height: parent.height - Theme.spaceMedium - Theme.labelSize - Theme.gap
                    count: root.results.length
                    currentIndex: Math.max(0, root.selectedIndex)
                    releaseIndex: root.dragTracking ? root.releaseIndex : -1
                    trackingCenter: root.dragCenter
                    tracking: root.dragTracking
                    visibleEachSide: 5
                    thumbnailsReady: root.thumbnailsReady
                    thumbnail: (index) => Wallpaper.stillUrl(root.results[index])
                    itemLabel: (index) => {
                        const path = root.results[index] || "";
                        const name = path.split("/").pop().replace(/\.[^.]+$/, "");
                        return Wallpaper.isVideo(path) ? name + " · Video" : name;
                    }
                    onSelected: (index) => root.select(index)
                }

                Text {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Theme.gap
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: reelArc.width
                    text: root.dragTracking ? "Release · " + reelArc.itemLabel(root.releaseIndex)
                        : (root.lockEditor ? root.lockSelectionError : Wallpaper.selectionError) || (Wallpaper.candidate ? "Opening " + Wallpaper.candidate.split("/").pop()
                            : root.selectedIndex >= 0 ? reelArc.itemLabel(root.selectedIndex)
                            : root.results.length ? "Choose a wallpaper" : "No matching wallpapers")
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: Theme.weightSemibold
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    color: (root.lockEditor ? root.lockSelectionError : Wallpaper.selectionError) && !root.dragTracking ? Theme.m3Error
                        : root.dragTracking ? Theme.m3Primary : Theme.m3OnSurfaceVariant
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                }
            }
        }
        GlassCard {
            id: header
            z: 6
            elevated: true
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real expansion: Motion.reveal(root.progress, 0, 1)
            readonly property bool bottomEdge: Config.barPosition === "bottom"
            readonly property real islandInset: Config.barFloating ? 0 : Config.barMargin
            readonly property size islandSize: SurfaceLayout.custom("island", root.windowOutput)
                ? SurfaceLayout.stripSize("island", root.windowOutput) : Qt.size(164, Theme.barHeight)
            readonly property real islandWidth: Math.min(islandSize.width, canvas.width - 2 * Theme.spaceMedium)
            readonly property real islandY: bottomEdge ? canvas.height - islandSize.height - islandInset : islandInset
            readonly property real edgeAttachment: !root.shellEditor && Config.barFloating ? 1 - Motion.reveal(expansion, 0, 0.12) : 0
            readonly property real availableWidth: Math.max(1, canvas.width - 2 * Theme.spaceLarge)
            property real expandedWidth: root.liveDesktop ? Math.min(780, availableWidth) : availableWidth
            Behavior on expandedWidth {
                enabled: root.open && !Config.reduceMotion
                NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut }
            }
            width: root.shellEditor ? availableWidth : islandWidth + (expandedWidth - islandWidth) * expansion
            height: root.shellEditor ? headerContent.implicitHeight + 2 * Theme.gap
                : islandSize.height + (headerContent.implicitHeight + 2 * Theme.gap - islandSize.height) * expansion
            y: root.shellEditor
                ? Theme.spaceLarge - (height + Theme.spaceLarge) * (1 - (Config.reduceMotion ? 1 : expansion))
                : islandY + (Theme.spaceLarge - islandY) * expansion
            radius: Theme.radiusPanel * expansion + Math.max(Theme.radius, islandSize.height / 2) * (1 - expansion)
            roundingPower: 2 + 2 * expansion
            attachedEdge: (bottomEdge ? -1 : 1) * edgeAttachment
            wingExtent: Theme.spaceMedium * edgeAttachment * edgeAttachment
            edgeJoinDepth: Math.max(1, wingExtent - 0.5)
            topLeftRadius: bottomEdge ? radius : radius * (1 - edgeAttachment)
            topRightRadius: topLeftRadius
            bottomLeftRadius: bottomEdge ? radius * (1 - edgeAttachment) : radius
            bottomRightRadius: bottomLeftRadius
            transform: TrackedStretch {
                subject: header
                offset: Qt.point(0, header.y - Theme.spaceLarge)
                amount: Motion.panelStretch
                fullSpeed: Motion.controlStretchSpeed
            }

            Text {
                anchors.centerIn: parent
                visible: !root.shellEditor && Config.showClock && opacity > 0
                opacity: 1 - Motion.reveal(header.expansion, 0, 0.26)
                text: Qt.formatDateTime(islandClock.date, Config.clockFormat)
                color: Theme.m3OnSurface
                font.family: Theme.font
                font.pixelSize: Theme.labelSize
                font.weight: Font.Medium
            }

            ColumnLayout {
                id: headerContent
                clip: true
                anchors.fill: parent
                anchors.margins: Theme.gap
                spacing: 0
                opacity: Motion.reveal(header.expansion, 0.48, 0.92)
                enabled: root.open && header.expansion > 0.8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.gap

                    Text {
                        Layout.leftMargin: Theme.gap
                        Layout.fillWidth: true
                        visible: header.width >= 710
                        text: root.shellEditor ? SurfaceLayout.names[editSession.scene] + " layout"
                            : root.lockEditor ? "Lock Screen Editor" : "Wallpaper Editor"
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.titleSize
                        font.weight: Theme.weightMedium
                        elide: Text.ElideRight
                    }

                    Segmented {
                        visible: !root.shellEditor
                        Layout.preferredWidth: Math.min(192, header.width * 0.32)
                        options: [
                            { value: "background", label: root.lockEditor ? "Background" : "Wallpapers" },
                            { value: "objects", label: root.lockEditor ? "Layout" : "Widgets" }
                        ]
                        current: root.section
                        onSelected: (value) => root.section = value
                    }

                    Item { Layout.fillWidth: header.width < 710 }
                    CanvasButton {
                        visible: root.shellEditor
                        text: "Reset layout"
                        onClicked: editSession.replace({}, editSession.options)
                    }
                    CanvasButton { visible: root.transactional; text: "Undo"; quiet: true; enabled: editSession.past.length > 0; onClicked: editSession.undo() }
                    CanvasButton { visible: root.transactional; text: "Redo"; quiet: true; enabled: editSession.future.length > 0; onClicked: editSession.redo() }
                    CanvasButton { text: root.transactional ? "Cancel" : "Done"; enabled: !root.saving; onClicked: Ui.closeWallpaper() }
                    CanvasButton { visible: root.transactional; text: root.saving ? "Saving…" : "Apply"; primary: true; enabled: root.canApply && !root.saving; onClicked: root.apply() }
                }

                ToolbarSection {
                    shown: root.saveError !== ""
                    naturalHeight: saveMessage.implicitHeight
                    Text {
                        id: saveMessage
                        y: Theme.gap
                        width: parent.width
                        text: root.saveError
                        wrapMode: Text.Wrap
                        color: Theme.m3Error
                        font.family: Theme.font
                        font.pixelSize: Theme.labelSize
                    }
                }

                ToolbarSection {
                    shown: root.canSnap
                    naturalHeight: layoutTools.implicitHeight
                    RowLayout {
                        id: layoutTools
                        y: Theme.gap
                        width: parent.width
                        spacing: Theme.gap

                        Item { Layout.fillWidth: true }
                        CanvasButton {
                            visible: root.liveDesktop
                            text: root.toolsOnLeft ? "Tools right" : "Tools left"
                            onClicked: root.toolsOnLeft = !root.toolsOnLeft
                        }
                        CanvasButton {
                            text: "Grid"
                            Accessible.description: "Show the 20-pixel layout grid"
                            checkable: true
                            checked: editSession.gridEnabled
                            onClicked: editSession.gridEnabled = checked
                        }
                        CanvasButton {
                            text: "Snap"
                            Accessible.description: editSession.gridEnabled ? "Snap to the grid" : "Snap to widget edges and centers"
                            checkable: true
                            checked: editSession.snapEnabled
                            onClicked: editSession.snapEnabled = checked
                        }
                    }
                }

                ToolbarSection {
                    shown: root.browsing
                    naturalHeight: wallpaperTools.implicitHeight
                    RowLayout {
                        id: wallpaperTools
                        y: Theme.gap
                        width: parent.width
                        spacing: Theme.gap

                        SurfaceInput {
                            id: searchBox
                            Layout.fillWidth: true
                            glyph: "\uf002"
                            placeholderText: "Search wallpapers"
                            text: root.search
                            onTextEdited: root.search = text
                        }

                        CanvasButton {
                            visible: root.search !== ""
                            glyph: "\uf00d"
                            Accessible.name: "Clear wallpaper search"
                            onClicked: root.search = ""
                        }

                        Segmented {
                            visible: !root.lockEditor
                            Layout.preferredWidth: Math.min(174, header.width * 0.30)
                            options: [{ value: "static", label: "Static" }, { value: "live", label: "Live" }]
                            current: root.mediaFilter
                            onSelected: (value) => root.mediaFilter = value
                        }

                        CanvasButton {
                            visible: !root.lockEditor
                            text: "Options"
                            checked: root.optionsOpen
                            onClicked: root.optionsOpen = !root.optionsOpen
                        }
                    }
                }

                ToolbarSection {
                    shown: root.browsing && Object.values(root.displayColors).some(color => color !== "unknown")
                    naturalHeight: wallpaperColors.implicitHeight
                    Flow {
                        id: wallpaperColors
                        y: Theme.gap
                        width: parent.width
                        spacing: Theme.gap

                        CanvasButton {
                            text: "All colors"
                            checked: root.colorFilter === ""
                            onClicked: root.colorFilter = ""
                        }

                        Repeater {
                            model: Wallpaper.colorGroups
                            delegate: CanvasButton {
                                required property var modelData
                                checked: root.colorFilter === modelData[0]
                                width: Theme.controlHeight
                                Accessible.name: modelData[1]
                                onClicked: root.colorFilter = checked ? "" : modelData[0]

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Theme.spaceLarge
                                    height: width
                                    radius: width / 2
                                    color: modelData[2]
                                    border.color: Theme.m3OnSurface
                                    border.width: parent.checked || parent.hovered ? 2 : 0
                                }
                            }
                        }
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            z: 5
            visible: root.optionsOpen
            onClicked: root.optionsOpen = false
        }

        GlassCard {
            id: options
            z: 7
            elevated: true
            anchors.top: header.bottom
            anchors.right: header.right
            anchors.topMargin: Theme.gap
            width: Math.min(328, header.width)
            height: optionColumn.implicitHeight + 2 * Theme.spaceSmall
            radius: Theme.radiusCard
            property real presence: root.optionsOpen && root.browsing ? 1 : 0
            visible: presence > 0
            enabled: root.optionsOpen
            opacity: presence
            scale: 0.96 + 0.04 * presence
            transformOrigin: Item.TopRight
            Behavior on presence { NumberAnimation { duration: Motion.contentIn; easing.type: Motion.easeOut } }

            Column {
                id: optionColumn
                width: parent.width - 2 * Theme.spaceSmall
                anchors.centerIn: parent
                spacing: Theme.gap

                SettingRow {
                    width: parent.width
                    title: "Loop live wallpaper"
                    description: "Play on reveal when off."
                    contentWidth: 46
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: editSession.value("wallpaperMotion") === "loop"
                        onToggled: Config.setValue("wallpaperMotion", checked ? "reveal" : "loop")
                    }
                }
                SettingRow {
                    width: parent.width
                    title: "Play in fullscreen"
                    contentWidth: 46
                    ToggleSwitch {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: editSession.value("wallpaperPlayFullscreen")
                        onToggled: Config.setValue("wallpaperPlayFullscreen", !checked)
                    }
                }

                CanvasButton {
                    visible: root.showMotionControls && !Wallpaper.videoBackendMissing && !Ui.wallpaperPreviewFailed && !root.reducedMotion
                    text: root.previewPaused ? "Play preview" : "Pause preview"
                    onClicked: root.previewPaused = !root.previewPaused
                }
                Text {
                    visible: root.showMotionControls && (Wallpaper.videoBackendMissing || Ui.wallpaperPreviewFailed || root.reducedMotion)
                    text: Wallpaper.videoBackendMissing ? "Video requires Qt Multimedia"
                        : Ui.wallpaperPreviewFailed ? "Video could not play" : "Reduced motion is on"
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    color: Theme.m3OnSurfaceVariant
                }
                Text {
                    text: "Wallpaper transitions · " + (root.transitionPool.length === 0 ? "Off"
                        : root.transitionPool.length === 1 ? "1 enabled" : root.transitionPool.length + " in rotation")
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    color: Theme.m3OnSurfaceVariant
                }
                Flow {
                    width: parent.width
                    spacing: Theme.spaceXSmall
                    Repeater {
                        model: Wallpaper.transitions
                        delegate: CanvasButton {
                            required property var modelData
                            text: modelData[1]
                            checkable: true
                            checked: root.transitionPool.includes(modelData[0])
                            onClicked: {
                                const next = root.transitionPool.includes(modelData[0])
                                    ? root.transitionPool.filter(id => id !== modelData[0])
                                    : [...root.transitionPool, modelData[0]];
                                Config.setValue("wallpaperTransitions", next);
                            }
                        }
                    }
                }
            }
        }

        GlassCard {
            elevated: true
            id: inspector
            z: 5
            width: Math.min(358, canvas.width * 0.36)
            x: root.liveDesktop && root.toolsOnLeft ? Theme.spaceLarge : parent.width - width - Theme.spaceLarge
            visible: root.inspectorOpen || root.inspectorProgress > 0
            opacity: root.inspectorProgress * (root.shellEditor ? Motion.reveal(root.progress, 0.1, 0.85) : 1)
            enabled: root.inspectorOpen && (!root.shellEditor || root.progress >= 0.86)
            scale: !root.shellEditor || Config.reduceMotion ? 1 : 0.95 + 0.05 * root.progress
            transformOrigin: Item.Right
            anchors.top: header.bottom
            anchors.topMargin: Theme.spaceLarge
            readonly property real availableHeight: Math.max(0, parent.height - y - Theme.spaceLarge)
            height: root.liveDesktop ? Math.min(availableHeight, canvasControls.contentHeight + 2 * Theme.spaceMedium)
                : availableHeight
            Behavior on height {
                enabled: root.liveDesktop && root.open && !Config.reduceMotion
                NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut }
            }
            Behavior on x { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
            radius: Theme.radiusLg
            transform: [
                Translate { x: root.shellEditor && !Config.reduceMotion ? Theme.spaceLarge * (1 - root.progress) : 0 },
                TrackedStretch {
                    subject: inspector
                    offset: Qt.point(Theme.spaceLarge * (1 - root.inspectorProgress), 0)
                    amount: Motion.panelStretch
                    fullSpeed: Motion.controlStretchSpeed / 3
                }
            ]

            CanvasEditor {
                id: canvasControls
                anchors.fill: parent
                anchors.margins: Theme.spaceMedium
                editor: editSession
                outputs: Quickshell.screens
                section: root.section
                selection: root.selection
                onChosen: (id) => root.selection = id
            }
        }

    }

}
