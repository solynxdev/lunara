import Quickshell
import "../.."
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// One Dynamic Island per monitor. The window is full-width but its input mask
// is the island itself, so windows underneath stay clickable. Shape changes
// spring; content follows the silhouette instead of leading it.
PanelWindow {
    id: root

    required property var modelData

    readonly property bool requestedBottom: Config.barPosition === "bottom"
    property bool bottomEdge: false
    property bool placementReady: false
    property real edgePresence: 1
    readonly property bool changingEdge: edgeDeparture.running || edgeArrival.running
    readonly property bool centered: launcherHere || (surfaceHere && (surfaceKind === "settings" || surfaceKind === "calendar"))
    readonly property real centerProgress: Util.clamp(silhouette.position.w / Math.max(1, screenHeight), 0, 1)
    readonly property real edgeInset: Config.barMargin * (1 - notchProgress)
    readonly property int inward: bottomEdge ? -1 : 1

    readonly property string screenName: modelData ? String(modelData.name) : ""
    readonly property bool workspaceDragHere: Ui.workspaceDragOwner?.screenName === screenName
    readonly property bool wallpaperEditorHere: (Ui.wallpaperOpen && Ui.requestScreen === screenName)
        || Ui.wallpaperMotionScreen === screenName
    readonly property var monitor: Hyprland.monitorFor(modelData)
    readonly property bool fullscreen: monitor && monitor.activeWorkspace
        ? monitor.activeWorkspace.hasFullscreen
        : false
    readonly property bool focused: Ui.targetScreen("") === screenName

    // A switch is a compositor event with no user-visible feedback of its own.
    // Show the new workspace for about a second, on the focused monitor only,
    // and never while a surface owns the island. The arming timer keeps the
    // popup from firing on login, when the monitor and workspace objects are
    // still being populated.
    readonly property var activeWorkspace: monitor && monitor.activeWorkspace
        ? monitor.activeWorkspace : null
    readonly property string workspaceKey: activeWorkspace
        ? String(activeWorkspace.id) + "\u001f" + String(activeWorkspace.name) : ""
    property string lastWorkspaceKey: ""
    property bool workspaceArmed: false

    Timer {
        interval: 1400
        running: true
        repeat: false
        onTriggered: {
            root.workspaceArmed = true;
            root.lastWorkspaceKey = root.workspaceKey;
        }
    }

    onWorkspaceKeyChanged: {
        if (!root.workspaceArmed) {
            root.lastWorkspaceKey = root.workspaceKey;
            return;
        }
        if (root.workspaceKey === "" || root.workspaceKey === root.lastWorkspaceKey)
            return;
        const previousId = Number(root.lastWorkspaceKey.split("\u001f")[0]);
        root.lastWorkspaceKey = root.workspaceKey;
        if (!root.canShowWorkspace())
            return;
        const workspace = root.activeWorkspace;
        if (!workspace)
            return;
        const name = String(workspace.name || "");
        const rawId = Number(workspace.id) || 0;
        if (name.startsWith("special:") || rawId < 1) {
            root.showSpecialWorkspace(name);
            return;
        }
        // The Hyprland config runs 100 slots per monitor in ten groups of ten
        // (config/variables workspaceCount/columns). Convert the absolute id
        // to the local slot so the popup shows the current group on both
        // monitors instead of only the absolute number.
        const localId = ((rawId - 1) % 100 + 100) % 100 + 1;
        const group = Math.floor((localId - 1) / 10);
        const slot = localId - group * 10;
        const monitorBase = Math.floor((rawId - 1) / 100) * 100;
        const base = monitorBase + group * 10 + 1;
        const detail = name !== String(rawId) && name !== String(localId) ? name : "";
        const previousLocal = previousId >= monitorBase + 1 && previousId <= monitorBase + 100
            ? previousId - monitorBase : 0;
        IslandState.showWorkspace(slot, detail, root.screenName, base, group + 1, "", previousLocal);
    }
    function canShowWorkspace() {
        return root.workspaceArmed && Config.showWorkspaces && root.focused && !root.surfaceHere && !root.workspaceDragHere
            && !root.launcherHere && !root.criticalHere && !root.fullscreen && !Lock.active;
    }

    function showSpecialWorkspace(name) {
        const clean = name.replace(/^special:/, "");
        const numeric = clean.match(/^([a-zA-Z0-9_.-]*?)([0-9]{1,6})$/);
        if (numeric && Number(numeric[2]) > 0) {
            const number = Number(numeric[2]);
            const base = Math.floor((number - 1) / 10) * 10 + 1;
            // The separator preserves an empty prefix for names such as "special:3".
            const padding = numeric[2][0] === "0" ? numeric[2].length : 0;
            const descriptor = numeric[1] + ":" + padding;
            IslandState.showWorkspace(number - base + 1, clean, root.screenName,
                base, Math.floor((number - 1) / 10) + 1, descriptor);
        } else {
            IslandState.showWorkspace(0, clean, root.screenName, 0, 0);
        }
    }

    function specialSlotName(descriptor, id) {
        const parts = descriptor.split(":");
        return parts[0] + String(id).padStart(Number(parts[1]), "0");
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activespecialv2" || !root.canShowWorkspace())
                return;
            const fields = event.parse(3);
            if (fields.length !== 3 || fields[2] !== root.screenName)
                return;
            if (fields[1] !== "")
                root.showSpecialWorkspace(fields[1]);
            else if (IslandState.osd.kind === "workspace" && IslandState.osd.screen === root.screenName)
                IslandState.hideOsd();
        }
    }
    readonly property bool launcherHere: Ui.launcherFor(screenName)
    readonly property string requestedSurface: Ui.surfaceFor(screenName)
    readonly property bool surfaceHere: requestedSurface !== ""

    // The surface is destroyed only after the island has swallowed it again.
    // Holding the content while the card springs closed keeps the transition
    // continuous instead of leaving an empty pane for 400 ms.
    property bool surfaceClosing: false
    property string lastSurface: ""
    readonly property bool surfaceMounted: surfaceHere || surfaceClosing
    readonly property string surfaceKind: requestedSurface || lastSurface

    property bool launcherClosing: false
    property real launcherHoldWidth: 0
    property real launcherHoldHeight: 0

    onRequestedSurfaceChanged: {
        if (root.requestedSurface !== "") {
            if (root.mediaExpanded)
                root.closeMedia();
            surfaceCloseTimer.stop();
            root.surfaceClosing = false;
            root.lastSurface = root.requestedSurface;
            Qt.callLater(() => {
                if (root.surfaceHere && root.surfaceKind !== "dashboard" && !root.fullscreen
                        && typeof root.requestActivate === "function")
                    root.requestActivate();
            });
        } else if (root.lastSurface !== "") {
            if (root.lastSurface === "dashboard") {
                root.hoverSuppressed = true;
                root.hoverIntent = false;
                intentTimer.stop();
                graceTimer.stop();
            }
            root.surfaceClosing = true;
            surfaceCloseTimer.restart();
        }
    }

    onTargetWidthChanged: {
        if (root.launcherHere)
            root.launcherHoldWidth = root.targetWidth - 2;
    }

    onTargetHeightChanged: {
        if (root.launcherHere)
            root.launcherHoldHeight = root.targetHeight;
    }

    Timer {
        id: surfaceCloseTimer
        interval: Motion.islandMorph
        onTriggered: {
            if (root.surfaceHere)
                return;
            root.surfaceClosing = false;
            root.lastSurface = "";
            Qt.callLater(() => {
                if (!root.surfaceMounted && !hoverHandler.hovered)
                    root.hoverSuppressed = false;
            });
        }
    }

    onLauncherHereChanged: {
        if (root.launcherHere) {
            if (root.mediaExpanded)
                root.closeMedia();
            launcherCloseTimer.stop();
            root.launcherHoldWidth = root.targetWidth - 2;
            root.launcherClosing = false;
            root.launcherHoldHeight = Math.max(root.launcherHoldHeight, root.targetHeight);
            Qt.callLater(() => {
                if (root.launcherHere && typeof root.requestActivate === "function")
                    root.requestActivate();
            });
        } else if (root.launcherHoldHeight > 0) {
            // Keep the window mapped at launcher size while the card springs
            // back into the pill; otherwise the shrinking launcher is clipped
            // by a window that already returned to the dormant height.
            root.launcherClosing = true;
            launcherCloseTimer.restart();
        }
    }

    Timer {
        id: launcherCloseTimer
        interval: Motion.islandMorph + 40
        onTriggered: {
            if (root.launcherHere)
                return;
            root.launcherClosing = false;
            root.launcherHoldHeight = 0;
        }
    }

    readonly property var mediaPlayers: Mpris.players.values || []
    readonly property var playingPlayer: mediaPlayers.find(item => item.isPlaying) || null
    property var lastPlayingPlayer: null
    readonly property var player: playingPlayer || (mediaPlayers.includes(lastPlayingPlayer)
        ? lastPlayingPlayer : mediaPlayers[0] || null)
    property var chosenPlayer: null
    property bool mediaExpanded: false
    readonly property var popupPlayer: mediaExpanded && mediaPlayers.includes(chosenPlayer) ? chosenPlayer : player

    function toggleMedia() {
        if (mediaExpanded) {
            closeMedia();
            return;
        }
        if (popupPlayer) {
            chosenPlayer = popupPlayer;
            mediaExpanded = true;
            IslandState.dismissMedia();
            Qt.callLater(() => {
                if (mediaExpanded && typeof root.requestActivate === "function")
                    root.requestActivate();
            });
        }
    }

    function closeMedia() {
        mediaExpanded = false;
        chosenPlayer = null;
        IslandState.dismissMedia();
        hoverIntent = false;
        hoverSuppressed = true;
        intentTimer.stop();
    }


    function reportTrack() {
        if (workspaceArmed && focused && !fullscreen && !mediaExpanded)
            IslandState.showMedia(player, screenName);
    }

    onPlayerChanged: {
        if (!player && mediaExpanded)
            closeMedia();
        else if (player && player.isPlaying)
            trackDebounce.restart();
    }

    onPlayingPlayerChanged: {
        if (playingPlayer)
            lastPlayingPlayer = playingPlayer;
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null
    readonly property bool muted: audio ? audio.muted : false
    readonly property real volume: audio ? audio.volume : 0
    readonly property var netDevice: findNetDevice()
    readonly property bool netConnected: netDevice ? netDevice.connected : false
    readonly property bool wifi: netDevice ? netDevice.type === DeviceType.Wifi : false
    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && battery.isPresent && battery.percentage > 0

    property bool hoverIntent: false
    // Set when a surface is dismissed with Esc or by losing focus. Suppresses
    // the peek state until the pointer leaves and enters again.
    property bool hoverSuppressed: false
    // The pointer is over the island and that hover should be visible. Esc
    // clears the lit state along with the peek, so closing lands on the same
    // dormant capsule the island rests in.
    readonly property bool hoverLit: hoverHandler.hovered && !hoverSuppressed
    readonly property real edgeGap: Math.abs(bottomEdge ? card.parent.height - card.y - card.height : card.y)
    readonly property real attachment: notchProgress * (1 - Motion.reveal(edgeGap, 0, Theme.spaceMedium))
    readonly property real notchExtent: Theme.spaceMedium * Math.pow(attachment, 2)
    readonly property real notchCorner: Math.min(1, 2 * attachment)
    readonly property real notchProgress: Util.clamp(notchMotion.position.x / Theme.spaceMedium, 0, 1)

    // Pull gesture: dragging away from the screen edge opens the dashboard.
    // The card only moves a fraction of the pointer distance, so it feels
    // elastic instead of detaching from the gesture.
    property real pullDistance: 0
    property bool pulling: false

    MotionSpring {
        id: silhouette
        target: Qt.vector4d(root.targetWidth, root.targetHeight, root.targetRadius,
            root.centered ? root.screenHeight : 0)
    }

    MotionSpring {
        id: notchMotion
        target: Qt.vector4d(Config.barFloating && !root.centered ? Theme.spaceMedium : 0, 0, 0, 0)
        tolerance: 0.025
    }

    MotionSpring {
        id: pullMotion
        target: Qt.vector4d(root.inward * Motion.rubberBand(root.pullDistance, 2 * Theme.spaceLarge), 0, 0, 0)
        tracking: root.pulling
        response: Motion.gestureResponse
    }

    MotionSpring {
        id: deformation
        target: Qt.vector4d(Math.log(Motion.axisStretch(silhouette.velocity.x, card.verticalSpeed,
            Motion.panelStretchSpeed, card.deformAmount)), 0, 0, 0)
        response: Motion.deformationResponse
        dampingRatio: Motion.deformationDamping
        tolerance: 0.0002
    }

    Component.onCompleted: {
        root.bottomEdge = root.requestedBottom;
        root.placementReady = true;
    }

    onRequestedBottomChanged: {
        if (!placementReady)
            return;
        if (requestedBottom === bottomEdge) {
            edgeDeparture.stop();
            edgeArrival.restart();
        } else if (!edgeDeparture.running) {
            edgeArrival.stop();
            edgeDeparture.restart();
        }
    }

    NumberAnimation {
        id: edgeDeparture
        target: root
        property: "edgePresence"
        to: 0
        duration: Motion.edgeDeparture
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.quickIn
        onFinished: {
            root.bottomEdge = root.requestedBottom;
            edgeArrival.restart();
            if (root.takesKeyboard && typeof root.requestActivate === "function")
                Qt.callLater(() => root.requestActivate());
        }
    }

    NumberAnimation {
        id: edgeArrival
        target: root
        property: "edgePresence"
        to: 1
        duration: Motion.edgeArrival
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.quickOut
    }

    readonly property bool criticalHere: IslandState.criticalActive && focused
    readonly property bool criticalInPanel: criticalHere && (launcherHere || surfaceHere)
    property real criticalInset: criticalInPanel ? Theme.controlHeight + Theme.gap : 0
    Behavior on criticalInset { NumberAnimation { duration: Motion.contentIn; easing.type: Motion.easeOut } }
    readonly property bool notificationHere: IslandState.notificationActive && focused
    readonly property bool osdHere: IslandState.osd.visible
        && (IslandState.osd.screen === "" ? focused : IslandState.osd.screen === screenName)
    readonly property bool mediaHere: Config.showMedia && root.popupPlayer !== null && !Lock.active
        && (root.mediaExpanded || (IslandState.mediaActive && IslandState.mediaPlayer === root.player
            && IslandState.mediaScreen === screenName))
    readonly property bool takesKeyboard: visible && !Lock.active && (root.launcherHere || (!root.fullscreen
        && ((root.surfaceHere && root.surfaceKind !== "dashboard") || (root.mediaExpanded && root.mediaHere))))
    readonly property bool bannerHover: root.mode === "notification" && hoverHandler.hovered
    readonly property bool mediaHover: root.mode === "media" && hoverHandler.hovered
    onBannerHoverChanged: IslandState.holdNotification(bannerHover)
    onMediaHoverChanged: IslandState.holdMedia(mediaHover)

    readonly property var surface: surfaceLoader.item
    readonly property real screenWidth: modelData ? modelData.width : width
    readonly property real screenHeight: modelData ? modelData.height : 1080
    readonly property real surfacePreferredWidth: root.surface ? root.surface.preferredWidth : 880
    readonly property real surfacePreferredHeight: root.surface ? root.surface.preferredHeight : 520
    readonly property bool dashboardControlsReady: surfaceHere && surfaceKind === "dashboard"
        && silhouette.position.x >= 164 + (targetWidth - 164) * 0.8
        && silhouette.position.y >= Theme.barHeight + (targetHeight - Theme.barHeight) * 0.8

    readonly property string mode: {
        if (launcherHere)
            return "launcher";
        if (surfaceHere)
            return "surface";
        if (criticalHere)
            return "critical";
        if (workspaceDragHere)
            return "peek";
        if (mediaHere && mediaExpanded)
            return "media";
        if (osdHere)
            return "osd";
        if (notificationHere)
            return "notification";
        if (mediaHere)
            return "media";
        if (hoverIntent && !hoverSuppressed && !surfaceClosing)
            return "peek";
        return "dormant";
    }

    readonly property bool customIsland: SurfaceLayout.custom("island", screenName)
    readonly property bool customExpanded: SurfaceLayout.custom("expanded", screenName)
    readonly property size islandSize: SurfaceLayout.stripSize("island", screenName)
    readonly property size expandedSize: SurfaceLayout.stripSize("expanded", screenName)

    readonly property var activeEntry: mode === "critical"
        ? IslandState.currentCritical
        : (mode === "notification" ? IslandState.notification : null)
    readonly property real targetWidth: {
        if (mode === "launcher")
            return Math.min(Config.launcherWidth, width - 48);
        if (mode === "surface")
            return Math.min(root.surfacePreferredWidth, root.screenWidth - 48);
        if (mode === "critical" || mode === "notification")
            return Math.min(456, root.screenWidth - 2 * Theme.spaceMedium);
        if (mode === "media")
            return Math.min(root.mediaExpanded ? 468 : 376, root.screenWidth - 2 * Theme.spaceMedium);
        if (mode === "peek")
            return root.customExpanded ? Math.min(root.expandedSize.width, root.screenWidth - 2 * Theme.spaceMedium) : 392;
        if (mode === "osd")
            return IslandState.osd.kind === "workspace" ? osdWorkspace.preferredWidth : 248;
        return root.customIsland ? Math.min(root.islandSize.width, root.screenWidth - 2 * Theme.spaceMedium) : 164;
    }

    readonly property real targetHeight: {
        if (mode === "launcher")
            return Math.max(1, Math.min(600, root.screenHeight - Theme.spaceLarge,
                Math.max(300, root.screenHeight * 0.64) + (criticalInPanel ? Theme.controlHeight + Theme.gap : 0)));
        if (mode === "surface")
            return Math.min(root.surfacePreferredHeight + (criticalInPanel ? Theme.controlHeight + Theme.gap : 0),
                root.screenHeight - 24);
        if (mode === "critical" || mode === "notification")
            return notificationContent.implicitHeight;
        if (mode === "media")
            return root.mediaExpanded ? 152 : Theme.barHeight;
        if (mode === "peek")
            return root.customExpanded ? root.expandedSize.height : Theme.barHeight + 2;
        if (mode === "osd")
            return IslandState.osd.kind === "workspace"
                ? (root.customIsland ? root.islandSize.height : Theme.barHeight)
                : Theme.barHeight + 2;
        return root.customIsland ? root.islandSize.height : Theme.barHeight;
    }

    // The corner target comes from the destination size, not the live spring
    // height. That keeps radius, rounding power and width/height on one shared
    // spring timeline instead of letting the corner chase the silhouette.
    readonly property real targetRadius: {
        if (root.mode === "surface" || root.mode === "launcher")
            return Math.min(Theme.radiusPanel,
                Math.min(root.targetWidth, root.targetHeight) / 2);
        if (root.mode === "dormant" || root.mode === "peek" || root.mode === "osd")
            return Math.max(root.targetHeight / 2, Theme.radius);
        if (root.mode === "media" && !root.mediaExpanded)
            return root.targetHeight / 2;
        // Notifications and critical alerts are cards, not capsules.
        return Math.min(Theme.radiusPanel,
            Math.min(root.targetWidth, root.targetHeight) / 2);
    }

    function findNetDevice() {
        const devices = Networking.devices.values || [];
        let fallback = null;
        for (let i = 0; i < devices.length; i++) {
            const device = devices[i];
            if (device.type !== DeviceType.Wifi && device.type !== DeviceType.Wired)
                continue;
            if (device.connected)
                return device;
            if (!fallback)
                fallback = device;
        }
        return fallback;
    }

    function workspaceOccupied(id) {
        const list = Hyprland.workspaces.values || [];
        for (let i = 0; i < list.length; i++) {
            if (Number(list[i].id) === Number(id))
                return true;
        }
        return false;
    }

    function adjustVolume(delta) {
        if (!root.audio)
            return;
        root.audio.muted = false;
        root.audio.volume = Util.clamp(root.audio.volume + delta, 0, 1);
        IslandState.showOsd(Util.volumeIcon(root.audio.volume, false), "Volume",
            root.audio.volume, root.screenName);
    }

    function activateAction(entry, identifier) {
        if (!entry)
            return;
        Notif.read(entry);
        Notif.invoke(entry, identifier);
    }

    function handleIslandClick(mouse) {
        if (root.mode === "critical") {
            IslandState.acknowledgeCritical();
            return;
        }
        if (root.mode === "notification") {
            if (mouse.button === Qt.MiddleButton)
                IslandState.dismissNotification();
            else if (mouse.button === Qt.LeftButton)
                root.openBanner();
            return;
        }
        if (root.mode === "media") {
            if (mouse.button === Qt.MiddleButton)
                root.closeMedia();
            else if (mouse.button === Qt.LeftButton)
                root.toggleMedia();
            return;
        }
        if (mouse.button === Qt.RightButton) {
            Notif.toggleDnd();
            return;
        }
        if (mouse.button === Qt.LeftButton)
            Ui.toggleDashboard(root.screenName);
    }

    function openBanner() {
        const entry = root.activeEntry;
        if (IslandState.previewBanner) {
            IslandState.dismissNotification();
            Ui.openSettings("notifications/popups", root.screenName);
            return;
        }
        if (entry && entry.actions.some(action => action.identifier === "default")) {
            root.activateAction(entry, "default");
            return;
        }
        Notif.read(entry);
        IslandState.dismissNotification();
        Ui.openNotifications(root.screenName);
    }

    // Closing a surface returns the island to its dormant capsule, even when
    // the pointer is still parked over it. Without the latch the island settles
    // into the wide hover peek, which reads as "the dashboard became a bar".
    // The latch clears on the next pointer enter, so hovering still peeks.
    function dismissSurfaces() {
        root.hoverSuppressed = true;
        root.hoverIntent = false;
        intentTimer.stop();
        graceTimer.stop();
        Ui.dismissSurface(root.surfaceKind);
    }

    screen: modelData
    visible: root.launcherHere || root.launcherClosing
        || ((!root.fullscreen || root.workspaceDragHere) && !root.wallpaperEditorHere)
    anchors {
        top: !root.bottomEdge
        bottom: root.bottomEdge
        left: true
        right: true
    }
    readonly property real tallLayerHeight: Math.min(root.screenHeight,
        Math.max(640 + 2 * Theme.spaceXLarge, (root.screenHeight + 640) / 2 + Theme.spaceLarge))
    readonly property real compactLayerHeight: Math.min(root.screenHeight,
        Math.max(140, root.islandSize.height + 2 * Config.barMargin + 2 * Theme.spaceXLarge))
    readonly property real requestedLayerHeight: root.surfaceMounted || root.launcherHere || root.launcherClosing
        ? root.tallLayerHeight
        : Math.min(root.screenHeight, Math.max(root.compactLayerHeight,
            root.targetHeight + 2 * Config.barMargin + 2 * Theme.spaceXLarge))
    property real heldLayerHeight: requestedLayerHeight

    onRequestedLayerHeightChanged: {
        if (requestedLayerHeight >= heldLayerHeight) {
            releaseLayer.stop();
            heldLayerHeight = requestedLayerHeight;
        } else {
            releaseLayer.restart();
        }
    }

    Timer {
        id: releaseLayer
        interval: Motion.islandMorph
        onTriggered: root.heldLayerHeight = root.requestedLayerHeight
    }

    implicitHeight: root.heldLayerHeight
    color: "transparent"
    exclusiveZone: Config.barReserve
        ? Math.ceil(root.customIsland ? root.islandSize.height : Theme.barHeight) + (Config.barFloating ? 0 : 2 * Config.barMargin)
        : 0
    exclusionMode: Config.barReserve ? ExclusionMode.Normal : ExclusionMode.Ignore
    focusable: visible && !Lock.active && (root.takesKeyboard
        || (!root.fullscreen && root.surfaceHere && root.surfaceKind === "dashboard"))

    // Above overlays so the island stays legible and clickable while a scrim
    // dims everything else.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lunara-island"
    WlrLayershell.keyboardFocus: root.focusable
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    // Keep keyboard focus on this surface as the pointer moves away. This is
    // the Hyprland focus-grab pattern used by Caelestia's drawers.
    HyprlandFocusGrab {
        id: launcherFocusGrab
        active: root.takesKeyboard
        windows: [root]
        onCleared: {
            if (root.changingEdge || !root.takesKeyboard)
                return;
            if (root.launcherHere)
                Ui.closeLauncher();
            else if (root.surfaceHere)
                root.dismissSurfaces();
            else if (root.mediaExpanded)
                root.closeMedia();
        }
    }

    ShortcutInhibitor {
        window: root
        enabled: root.takesKeyboard && root.surfaceKind === "settings" && Ui.capturingKeys
    }

    // The surface lives in this window, so Escape can be handled here even
    // when a text field inside the surface has focus.
    Shortcut {
        sequence: "Escape"
        enabled: (root.surfaceHere || root.mediaExpanded) && !root.fullscreen && !Ui.capturingKeys
        onActivated: {
            if (root.mediaExpanded)
                root.closeMedia();
            else if (root.surfaceKind === "settings" && Ui.settingsTab.includes("/"))
                Ui.selectSettingsTab(Ui.settingsTab.split("/")[0]);
            else
                root.dismissSurfaces();
        }
    }

    SystemClock {
        id: clock
        precision: Config.clockShowSeconds ? SystemClock.Seconds : SystemClock.Minutes
        enabled: true
    }

    Connections {
        target: root.player
        function onPostTrackChanged() { trackDebounce.restart(); }
        function onTrackTitleChanged() { trackDebounce.restart(); }
        function onTrackArtistChanged() { trackDebounce.restart(); }
        function onIsPlayingChanged() {
            if (root.player && root.player.isPlaying)
                trackDebounce.restart();
        }
    }

    Timer {
        id: trackDebounce
        interval: Motion.fast
        onTriggered: root.reportTrack()
    }

    Timer {
        id: intentTimer
        interval: Motion.hoverIntent
        onTriggered: {
            if (!root.surfaceMounted && !root.launcherHere && !root.hoverSuppressed && hoverHandler.hovered)
                root.hoverIntent = true;
        }
    }

    Timer {
        id: graceTimer
        interval: Motion.hoverGrace
        onTriggered: root.hoverIntent = false
    }

    // Only the island accepts input; the rest of the strip is see-through.
    mask: Lock.active || ((launcherClosing || surfaceClosing) && !launcherHere && !surfaceHere)
        ? emptyInput : islandMask

    Region { id: emptyInput }
    Region {
        id: islandMask
        item: root.edgePresence > 0.12 ? card : null
        radius: 0
        topLeftRadius: card.topLeftRadius
        topRightRadius: card.topRightRadius
        bottomLeftRadius: card.bottomLeftRadius
        bottomRightRadius: card.bottomRightRadius
        Region {
            x: card.x - islandMask.notchRadius
            y: card.y
            width: !root.bottomEdge ? islandMask.notchRadius : 0
            height: width
            Region {
                x: card.x - 2 * islandMask.notchRadius; y: card.y
                width: 2 * islandMask.notchRadius; height: width
                intersection: Intersection.Subtract
                shape: RegionShape.Ellipse
            }
        }
        Region {
            x: card.x + card.width
            y: card.y
            width: !root.bottomEdge ? islandMask.notchRadius : 0
            height: width
            Region {
                x: card.x + card.width; y: card.y
                width: 2 * islandMask.notchRadius; height: width
                intersection: Intersection.Subtract
                shape: RegionShape.Ellipse
            }
        }
        Region {
            x: card.x - islandMask.notchRadius
            y: card.y + card.height - islandMask.notchRadius
            width: root.bottomEdge ? islandMask.notchRadius : 0
            height: width
            Region {
                x: card.x - 2 * islandMask.notchRadius; y: card.y + card.height - 2 * islandMask.notchRadius
                width: 2 * islandMask.notchRadius; height: width
                intersection: Intersection.Subtract
                shape: RegionShape.Ellipse
            }
        }
        Region {
            x: card.x + card.width
            y: card.y + card.height - islandMask.notchRadius
            width: root.bottomEdge ? islandMask.notchRadius : 0
            height: width
            Region {
                x: card.x + card.width; y: card.y + card.height - 2 * islandMask.notchRadius
                width: 2 * islandMask.notchRadius; height: width
                intersection: Intersection.Subtract
                shape: RegionShape.Ellipse
            }
        }
        readonly property real notchRadius: root.edgePresence > 0.12 ? root.notchExtent : 0
    }

    // Use the compositor's own background blur (ext-background-effect-v1)
    // instead of approximating glass inside the shell. The region tracks the
    // island silhouette, so the blur grows and shrinks with the card.
    BackgroundEffect.blurRegion: Config.blurSurfaces ? islandMask : null

    // Render the same blurred active/inactive shadow treatment as Hyprland.
    // Extend the source silhouette through the notch corners so the shadow
    // follows the complete shape in both edge positions.
    Item {
        id: islandShadowSource
        x: card.x - 16
        y: card.y - 16
        width: card.width + 32
        height: card.height + 32
        visible: false
        layer.enabled: true

        Squircle {
            x: 16
            y: 16
            width: card.width
            height: card.height
            radius: card.radius
            topLeftRadius: card.topLeftRadius
            topRightRadius: card.topRightRadius
            bottomLeftRadius: card.bottomLeftRadius
            bottomRightRadius: card.bottomRightRadius
            roundingPower: card.roundingPower
            wingExtent: card.wingExtent
            attachedEdge: card.attachedEdge
            // The shadow is its own opaque silhouette. The visible card is
            // translucent glass, but a translucent shadow source would weaken
            // the halo and let the effect darken what should be blurred.
            color: Theme.base
            clipContent: false
        }

    }

    // MultiEffect always paints its source, which would turn the glass back
    // into an opaque slab. Capture the same silhouette as a mask and invert it
    // so only the halo outside the card survives; the card interior stays
    // transparent for the compositor blur.
    Item {
        id: islandShadowMask
        x: islandShadowSource.x
        y: islandShadowSource.y
        width: islandShadowSource.width
        height: islandShadowSource.height

        Squircle {
            x: 16
            y: 16
            width: card.width
            height: card.height
            radius: card.radius
            topLeftRadius: card.topLeftRadius
            topRightRadius: card.topRightRadius
            bottomLeftRadius: card.bottomLeftRadius
            bottomRightRadius: card.bottomRightRadius
            roundingPower: card.roundingPower
            wingExtent: card.wingExtent
            attachedEdge: card.attachedEdge
            color: "white"
            clipContent: false
        }

    }

    ShaderEffectSource {
        id: islandShadowMaskSource
        sourceItem: islandShadowMask
        hideSource: true
        live: true
        recursive: false
    }

    MultiEffect {
        x: islandShadowSource.x
        y: islandShadowSource.y
        width: islandShadowSource.width
        height: islandShadowSource.height
        source: islandShadowSource
        opacity: root.edgePresence
        autoPaddingEnabled: false
        shadowEnabled: true
        shadowColor: root.takesKeyboard || root.hoverLit ? Theme.shadowStrong : Theme.shadow
        shadowBlur: 0.8
        blurMax: 12
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
        shadowScale: 1
        maskEnabled: true
        maskSource: islandShadowMaskSource
        maskInverted: true
    }

    GlassCard {
        id: card
        elevated: true
        anchors.horizontalCenter: parent.horizontalCenter
        readonly property real travelSpeed: silhouette.velocity.w * Math.max(0,
            (root.screenHeight - silhouette.position.y) / (2 * Math.max(1, root.screenHeight)))
        readonly property real verticalSpeed: root.inward * ((1 - root.centerProgress) * silhouette.velocity.y / 2
            + travelSpeed) + pullMotion.velocity.x
            + root.inward * (edgeDeparture.running ? -1 : 1)
                * Motion.tweenSpeed(root.edgePresence, Theme.spaceLarge,
                    edgeDeparture.running ? Motion.edgeDeparture : Motion.edgeArrival)
        readonly property real deformAmount: root.surfaceMounted || root.launcherHere || root.launcherClosing
            ? Motion.panelStretch : Motion.cardStretch
        readonly property real stretchX: Math.exp(deformation.position.x)
        readonly property real edgeY: root.bottomEdge ? parent.height - height - root.edgeInset : root.edgeInset
        readonly property real centerY: (root.screenHeight - height) / 2
            - (root.bottomEdge ? root.screenHeight - parent.height : 0)
        y: edgeY + (centerY - edgeY) * root.centerProgress + pullMotion.position.x
            - root.inward * Theme.spaceLarge * (1 - root.edgePresence)
        opacity: root.edgePresence
        width: silhouette.position.x * stretchX * pressScale
        height: silhouette.position.y / stretchX * pressScale
        // The island is a thin bar, so its radius is allowed to exceed half
        // the height. The shader then stretches the end curves horizontally
        // instead of clamping them into a flat-sided capsule. Big surfaces
        // still resolve to a normal isotropic squircle.
        radius: silhouette.position.z
        // A circular/elliptical corner reads as a smooth curve on a bar.
        // roundingPower > 2 would flatten the middle of each end again. Once
        // the island is tall enough to be a card, the corner returns to the
        // same superellipse power Hyprland uses for windows.
        roundingPower: 2 + 2 * Motion.reveal(height - 2 * radius, 0, Theme.spaceXLarge)
        borderColor: root.criticalHere ? Theme.m3Error : Theme.shadowEdge
        attachedEdge: root.inward * root.attachment
        wingExtent: root.notchExtent
        edgeJoinDepth: Math.max(1, root.notchExtent - 0.5)
        // Surfaces are clipped while the card grows and shrinks around them.
        // A rectangular clip host is used instead of Squircle.clipContent: the
        // shader mask path is expensive and suppresses the loaded content, and
        // every surface keeps its own padding away from the corners.
        clipContent: false
        property real pressScale: press.pressed && !root.pulling ? Motion.pressedScale : 1

        Behavior on borderColor { ColorAnimation { duration: Motion.fast } }
        Behavior on color { ColorAnimation { duration: Motion.slow } }
        Behavior on pressScale {
            NumberAnimation {
                duration: press.pressed ? Motion.press : Motion.release
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.quickOut
            }
        }
        topLeftRadius: !root.bottomEdge ? radius * (1 - root.notchCorner) : radius
        topRightRadius: !root.bottomEdge ? radius * (1 - root.notchCorner) : radius
        bottomLeftRadius: root.bottomEdge ? radius * (1 - root.notchCorner) : radius
        bottomRightRadius: root.bottomEdge ? radius * (1 - root.notchCorner) : radius

        HoverHandler {
            id: hoverHandler
            cursorShape: root.surfaceHere || root.mediaExpanded ? Qt.ArrowCursor : Qt.PointingHandCursor
            onHoveredChanged: {
                if (root.surfaceMounted || root.launcherHere)
                    return;
                if (!hovered)
                    root.hoverSuppressed = false;
                if (root.hoverSuppressed)
                    return;
                if (hovered) {
                    graceTimer.stop();
                    intentTimer.restart();
                } else {
                    intentTimer.stop();
                    graceTimer.restart();
                }
            }
        }

        // Glass edge light. Only the top edge catches the light, so the card
        // reads as a surface rather than a filled rectangle.
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: 1
                leftMargin: parent.radius * 0.75
                rightMargin: parent.radius * 0.75
            }
            height: 1
            opacity: (root.hoverLit ? 0.11 : 0.065) * (1 - root.attachment)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: "white" }
                GradientStop { position: 1.0; color: "transparent" }
            }
            Behavior on opacity { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
        }

        MouseArea {
            id: press
            anchors.fill: parent
            enabled: !root.surfaceHere && !root.launcherHere
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

            property real startY: 0
            property real pullSpeed: 0
            property double sampledAt: 0
            property int pressedButton: Qt.NoButton
            property bool dragged: false

            // Map to the window root rather than using mouse.y: the card itself
            // moves with the pull, so local coordinates would shrink the
            // measured distance and make the 44 px threshold unreachable.
            function pointerY(mouse) {
                return mapToItem(null, mouse.x, mouse.y).y;
            }

            onPressed: (mouse) => {
                pressedButton = mouse.button;
                startY = pointerY(mouse);
                dragged = false;
                pullSpeed = 0;
                sampledAt = Date.now();
            }
            onPositionChanged: (mouse) => {
                if (!pressed || pressedButton !== Qt.LeftButton)
                    return;
                const pointerPosition = pointerY(mouse);
                const edgeDelta = !root.bottomEdge
                    ? pointerPosition - startY
                    : startY - pointerPosition;
                if (dragged || edgeDelta > 6) {
                    const now = Date.now();
                    const next = Util.clamp(edgeDelta, 0, 120);
                    const seconds = (now - sampledAt) / 1000;
                    if (seconds > 0)
                        pullSpeed = Util.clamp((next - root.pullDistance) / seconds, -1200, 1200);
                    sampledAt = now;
                    dragged = true;
                    root.pulling = true;
                    root.pullDistance = next;
                }
            }
            onReleased: {
                if (!dragged)
                    return;
                const speed = Date.now() - sampledAt < Motion.velocityTimeout ? pullSpeed : 0;
                const projected = root.pullDistance + Util.clamp(speed * Motion.flickTime, -18, 18);
                root.pulling = false;
                root.pullDistance = 0;
                pullMotion.carryVelocity(Qt.vector4d(root.inward * speed * 0.22, 0, 0, 0));
                if (projected > 44)
                    Ui.openDashboard(root.screenName);
            }
            onCanceled: {
                root.pulling = false;
                root.pullDistance = 0;
            }
            onClicked: (mouse) => {
                if (dragged) {
                    dragged = false;
                    return;
                }
                root.handleIslandClick(mouse);
            }
        }

        Item {
            id: cardContent
            anchors.centerIn: parent
            width: Math.max(1, silhouette.position.x)
            height: Math.max(1, silhouette.position.y)
            transform: Scale {
                origin.x: cardContent.width / 2
                origin.y: cardContent.height / 2
                xScale: card.stretchX * card.pressScale
                yScale: card.pressScale / card.stretchX
            }

            Repeater {
                model: ["island", "expanded"]
                delegate: Loader {
                    id: customContent
                    required property string modelData
                    readonly property bool compact: modelData === "island"
                    readonly property bool shown: compact ? root.mode === "dormant" : root.mode === "peek"
                    anchors.fill: parent
                    opacity: shown ? 1 : 0
                    enabled: shown && (compact || cardContent.width >= root.targetWidth * 0.8)
                    active: (compact ? root.customIsland : root.customExpanded) && (shown || opacity > 0)
                    Behavior on opacity { NumberAnimation { duration: Motion.contentIn; easing.type: Motion.easeOut } }
                    sourceComponent: IslandStrip {
                        scene: customContent.modelData
                        screenName: root.screenName
                        interactive: !customContent.compact && customContent.enabled
                    }
                }
            }

            Row {
                id: dormantContent
                visible: !root.launcherHere && !root.customIsland
                anchors.centerIn: parent
                spacing: Theme.gap
                enabled: root.mode === "dormant"
                property real presence: enabled ? 1 : 0
                opacity: presence * (1 - Motion.reveal(cardContent.height, Theme.barHeight + Theme.gap,
                    Theme.barHeight + Theme.spaceXLarge))
                scale: enabled ? 1 : 0.96

                Behavior on presence { NumberAnimation { duration: dormantContent.enabled ? Motion.contentIn : Motion.contentOut; easing.type: Motion.easeOut } }
                Behavior on scale { NumberAnimation { duration: dormantContent.enabled ? Motion.contentIn : Motion.contentOut; easing.type: Motion.easeOut } }

                Squircle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.criticalHere
                        ? Theme.m3Error
                        : (root.mediaHere || root.notificationHere ? Theme.m3Primary : Theme.m3OnSurfaceVariant)

                    SequentialAnimation on opacity {
                        running: root.criticalHere
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 780; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 780; easing.type: Easing.InOutSine }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    // The dashboard owns the clock while it is open. Keeping the
                    // island clock here would show two times at once and break the
                    // single moving clock the whole open transition depends on.
                    visible: Config.showClock
                    text: Qt.formatDateTime(clock.date, Config.clockFormat)
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: Font.Medium
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Config.dnd
                    text: "\uf186"
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.captionSize
                }
            }

            // Opposite-edge anchors keep the status cluster pinned to the right
            // while the island grows. The old RowLayout let the icons start outside
            // the card and slide in with the spring. Each group fades in place.
            Item {
                id: peekContent
                visible: !root.launcherHere && !root.customExpanded
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMedium
                anchors.rightMargin: Theme.spaceMedium
                readonly property bool showing: root.mode === "peek"
                readonly property real reveal: Motion.reveal(cardContent.width, 164,
                    Math.max(165, (root.customExpanded ? root.expandedSize.width : 392) * 0.94))
                enabled: showing && reveal >= 0.8
                opacity: showing ? 1 : reveal

                Row {
                    id: peekLeft
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.gap
                    opacity: peekContent.showing ? 1 : 0
                    Behavior on opacity { enabled: !peekContent.showing; NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut } }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDateTime(clock.date, Config.clockFormat)
                        visible: Config.showClock
                        color: Theme.m3OnSurface
                        font.family: Theme.font
                        font.pixelSize: Theme.labelSize
                        font.weight: Font.Medium
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDateTime(clock.date, "ddd dd MMM")
                        visible: Config.showClock
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                    }
                }

                RowLayout {
                    id: peekTrack
                    anchors {
                        left: peekLeft.right
                        right: peekRight.left
                        leftMargin: 14
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 6
                    visible: Config.showMedia && root.player !== null
                    opacity: peekContent.showing ? 1 : 0
                    Behavior on opacity { enabled: !peekContent.showing; NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut } }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.player ? (root.player.trackTitle || root.player.identity || "") : ""
                        color: peekMediaArea.containsMouse ? Theme.m3Primary : Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                        elide: Text.ElideRight
                        maximumLineCount: 1

                        TouchArea {
                            id: peekMediaArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            actionName: "Open media controls"
                            onClicked: root.toggleMedia()
                            onKeyboardActivated: root.toggleMedia()
                        }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        visible: peekArtist.text !== ""
                        implicitWidth: 1
                        implicitHeight: Theme.captionSize
                        color: Theme.glassBorder
                    }

                    Text {
                        id: peekArtist
                        Layout.maximumWidth: 120
                        text: root.player ? (root.player.trackArtist || "") : ""
                        color: Theme.m3OnSurfaceVariant
                        font.family: Theme.font
                        font.pixelSize: Theme.captionSize
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                }

                Row {
                    id: peekRight
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    GlyphButton {
                        visible: Config.showVolume
                        actionName: "Sound settings"
                        onClicked: Ui.openSettings("sound", root.screenName)
                        glyph: Util.volumeIcon(root.volume, root.muted)
                        tint: root.muted ? Theme.m3Outline : Theme.m3OnSurfaceVariant
                        opacity: peekContent.showing ? 1 : 0
                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: (event) => {
                                const delta = event.angleDelta.y || event.pixelDelta.y;
                                if (delta)
                                    root.adjustVolume(delta > 0 ? 0.05 : -0.05);
                                event.accepted = delta !== 0;
                            }
                        }
                        Behavior on opacity { enabled: !peekContent.showing; NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut } }
                    }

                    GlyphButton {
                        visible: Config.showNetwork
                        actionName: "Wi-Fi settings"
                        onClicked: Ui.openSettings("wifi", root.screenName)
                        glyph: Util.networkIcon(root.netConnected, root.wifi)
                        selected: root.netConnected
                        tint: root.netConnected ? Theme.m3OnSurfaceVariant : Theme.m3Outline
                        opacity: peekContent.showing ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: peekContent.showing ? Motion.contentIn + Motion.stagger : Motion.contentOut; easing.type: Motion.easeOut } }
                    }

                    GlyphButton {
                        visible: Config.showNetwork && !!root.bluetoothAdapter
                        actionName: "Bluetooth settings"
                        onClicked: Ui.openSettings("bluetooth", root.screenName)
                        glyph: "\uf293"
                        selected: root.bluetoothAdapter?.enabled ?? false
                        opacity: peekContent.showing ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: peekContent.showing ? Motion.contentIn + 2 * Motion.stagger : Motion.contentOut; easing.type: Motion.easeOut } }
                    }

                    Item {
                        visible: Config.showBattery && root.hasBattery
                        width: batteryReadout.implicitWidth
                        height: Theme.spaceXLarge
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: peekContent.showing ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: peekContent.showing ? Motion.contentIn + 3 * Motion.stagger : Motion.contentOut; easing.type: Motion.easeOut } }


                        Row {
                            id: batteryReadout
                            anchors.centerIn: parent
                            spacing: Theme.spaceXSmall
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Util.batteryIcon(root.battery ? root.battery.percentage : 0,
                                    root.battery ? root.battery.state === UPowerDeviceState.Charging : false)
                                color: Theme.m3OnSurfaceVariant
                                font.family: Theme.iconFont
                                font.pixelSize: Theme.captionSize
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: Config.showBatteryPercent
                                text: root.battery ? Math.round(root.battery.percentage) : 0
                                color: Theme.m3OnSurfaceVariant
                                font.family: Theme.font
                                font.pixelSize: Theme.captionSize
                            }
                        }

                        TouchArea {
                            anchors.fill: parent
                            anchors.margins: -Theme.spaceXSmall
                            actionName: "Battery settings"
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Ui.openSettings("power", root.screenName)
                            onKeyboardActivated: Ui.openSettings("power", root.screenName)
                        }
                    }

                    GlyphButton {
                        visible: Config.showNotifications
                        actionName: "Notifications"
                        glyph: "\uf0f3"
                        tint: Notif.unread > 0 ? Theme.m3Primary : Theme.m3OnSurfaceVariant
                        badge: Notif.unread > 0
                        opacity: peekContent.showing ? 1 : 0
                        Behavior on opacity { enabled: !peekContent.showing; NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut } }
                        onClicked: Ui.openNotifications(root.screenName)
                    }
                }
            }

            MediaPopup {
                id: mediaContent
                anchors.fill: parent
                player: visible ? root.popupPlayer : null
                expanded: root.mediaExpanded
                bottomEdge: root.bottomEdge
                players: root.mediaPlayers
                enabled: root.mode === "media"
                visible: opacity > 0 && !root.launcherHere
                property real presence: enabled ? 1 : 0
                opacity: presence
                Behavior on presence {
                    NumberAnimation { duration: mediaContent.enabled ? Motion.contentIn : Motion.contentOut; easing.type: Motion.easeOut }
                }
                onToggleExpanded: root.toggleMedia()
                onPlayerSelected: (player) => root.chosenPlayer = player
            }

            NotificationBanner {
                id: notificationContent
                anchors.fill: parent
                property var retainedEntry: null
                property bool retainedCritical: false
                property real presence: enabled ? 1 : 0
                entry: root.activeEntry || retainedEntry
                layoutWidth: Math.min(456, root.screenWidth - 2 * Theme.spaceMedium)
                critical: root.mode === "critical" || (!enabled && retainedCritical)
                queuedCritical: IslandState.criticalQueue.length
                remaining: IslandState.notificationRatio
                enabled: root.mode === "notification" || root.mode === "critical"
                visible: opacity > 0 && !root.launcherHere
                opacity: presence
                Behavior on presence {
                    NumberAnimation { duration: notificationContent.enabled ? Motion.contentIn : Motion.contentOut; easing.type: Motion.easeOut }
                }
                onPresenceChanged: {
                    if (!enabled && presence === 0) {
                        retainedEntry = null;
                        retainedCritical = false;
                    }
                }
                Connections {
                    target: root
                    function onActiveEntryChanged() {
                        if (root.activeEntry) {
                            notificationContent.retainedEntry = root.activeEntry;
                            notificationContent.retainedCritical = root.mode === "critical";
                        }
                    }
                }
                onDismissed: {
                    if (critical)
                        IslandState.acknowledgeCritical();
                    else
                        IslandState.dismissNotification();
                }
                onInvoked: (identifier) => root.activateAction(root.activeEntry, identifier)
            }

            RowLayout {
                id: osdContent
                visible: !root.launcherHere && IslandState.osd.kind !== "workspace"
                anchors.centerIn: parent
                spacing: Theme.gap
                enabled: root.mode === "osd"
                opacity: enabled ? 1 : 0
                scale: enabled ? 1 : 0.97

                Behavior on opacity { enabled: !osdContent.enabled; NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut } }
                Behavior on scale { NumberAnimation { duration: osdContent.enabled ? Motion.contentIn : Motion.contentOut; easing.type: Motion.easeOut } }

                Text {
                    text: IslandState.osd.icon
                    color: Theme.m3Primary
                    font.family: Theme.iconFont
                    font.pixelSize: Theme.labelSize
                }

                Text {
                    text: IslandState.osd.label
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.labelSize
                    font.weight: Font.Medium
                }

                Text {
                    visible: IslandState.osd.value >= 0
                    text: IslandState.osd.value >= 0 ? Math.round(IslandState.osd.value * 100) + "%" : ""
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                }
            }

            Item {
                id: osdWorkspace
                readonly property int activeSlot: IslandState.osd.ws
                readonly property int groupBase: IslandState.osd.wsBase
                readonly property bool namedOnly: groupBase <= 0
                readonly property string specialGroup: IslandState.osd.wsSpecial || ""
                readonly property bool numbered: !namedOnly && specialGroup === ""
                readonly property int monitorBase: numbered ? groupBase - (IslandState.osd.wsGroup - 1) * 10 : groupBase
                readonly property int activeIndex: numbered ? IslandState.osd.wsLocal - 1 : activeSlot - 1
                readonly property int previousIndex: (IslandState.osd.wsPreviousLocal || 0) - 1
                readonly property bool enteringGroup: numbered && previousIndex >= 0
                    && Math.floor(previousIndex / 10) !== Math.floor(activeIndex / 10)
                readonly property real groupWidth: Math.min(groupBadge.implicitWidth + Theme.gap, Theme.spaceXLarge + Theme.gap)
                readonly property real preferredWidth: Math.min(Math.max(1, root.screenWidth - 2 * Theme.spaceMedium),
                    namedOnly ? Math.max(112, Math.min(320, specialLabel.implicitWidth + 2 * Theme.spaceLarge))
                        : 11 * 28 + groupWidth + 3 * Theme.gap)

                visible: !root.launcherHere && IslandState.osd.kind === "workspace"
                anchors.centerIn: parent
                width: Math.max(1, Math.min(preferredWidth, cardContent.width) - 2 * Theme.gap)
                height: cardContent.height
                clip: true
                enabled: root.mode === "osd"
                opacity: enabled ? 1 : 0

                Behavior on opacity {
                    enabled: !osdWorkspace.enabled
                    NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut }
                }

                Text {
                    id: specialLabel
                    visible: osdWorkspace.namedOnly
                    anchors.centerIn: parent
                    width: Math.max(1, parent.width - Theme.spaceMedium)
                    horizontalAlignment: Text.AlignHCenter
                    text: IslandState.osd.wsName || "Special workspace"
                    color: Theme.m3OnSurface
                    font.family: Theme.font
                    font.pixelSize: Theme.bodySize
                    font.weight: Theme.weightSemibold
                    elide: Text.ElideRight
                }

                Text {
                    id: groupBadge
                    visible: !osdWorkspace.namedOnly
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: osdWorkspace.groupWidth
                    horizontalAlignment: Text.AlignHCenter
                    text: osdWorkspace.specialGroup !== "" ? IslandState.osd.wsName : "#" + IslandState.osd.wsGroup
                    elide: Text.ElideRight
                    color: Theme.m3OnSurfaceVariant
                    font.family: Theme.font
                    font.pixelSize: Theme.captionSize
                    font.weight: Theme.weightSemibold
                }

                WorkspaceCarousel {
                    visible: !osdWorkspace.namedOnly
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: Math.min(osdWorkspace.groupWidth / 2 + Theme.gap,
                        Math.max(0, (parent.width - 3 * Theme.controlHeight) / 2))
                    width: Math.max(1, Math.min(parent.width, osdWorkspace.preferredWidth - osdWorkspace.groupWidth - 3 * Theme.gap))
                    height: Math.min(parent.height, implicitHeight)
                    activeIndex: osdWorkspace.activeIndex
                    totalSlots: osdWorkspace.numbered ? 100 : 10
                    presenting: osdWorkspace.enabled && osdWorkspace.visible && !osdWorkspace.namedOnly
                    entryIndex: osdWorkspace.enteringGroup ? osdWorkspace.previousIndex : -1
                    groupLabel: groupBadge.text
                    occupied: (index) => {
                        const id = osdWorkspace.monitorBase + index;
                        if (osdWorkspace.specialGroup === "")
                            return root.workspaceOccupied(id);
                        const name = "special:" + root.specialSlotName(osdWorkspace.specialGroup, id);
                        return (Hyprland.workspaces.values || []).some(workspace => workspace.name === name);
                    }
                    onSelected: (index) => {
                        const id = osdWorkspace.monitorBase + index;
                        if (osdWorkspace.specialGroup === "") {
                            Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
                        } else if (index !== confirmedIndex) {
                            const name = root.specialSlotName(osdWorkspace.specialGroup, id);
                            Hyprland.dispatch('hl.dsp.workspace.toggle_special("' + name + '")');
                        }
                    }
                }
            }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: Theme.spaceMedium
                    rightMargin: Theme.spaceMedium
                    bottomMargin: Theme.spaceXSmall
                }
                height: 2
                radius: height / 2
                color: Theme.glassPanelHover
                opacity: root.mode === "osd" && IslandState.osd.value >= 0 ? 0.9 : 0
                visible: width > 0

                Rectangle {
                    anchors.left: parent.left
                    height: parent.height
                    width: parent.width * Util.clamp(IslandState.osd.value, 0, 1)
                    radius: parent.radius
                    color: Theme.m3Primary
                    Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }
                }
            }

            // Launcher content lives inside the card and is clipped to it. The
            // island grows first and the content fades in with the silhouette, so
            // opening reads as bar → launcher instead of a full-size menu floating
            // over the desktop while the bar catches up.
            Item {
                id: launcherClip
                anchors.fill: parent
                anchors.margins: 1
                anchors.bottomMargin: 1 + root.criticalInset
                clip: root.launcherHere || root.launcherClosing
                visible: clip && !root.surfaceHere
                enabled: root.launcherHere

                Loader {
                    id: launcherLoader
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Conditional opposing anchors can briefly be active together
                    // during an edge change and overwrite the loader's height.
                    y: root.bottomEdge ? parent.height - height : 0
                    width: Math.max(Math.min(460, root.launcherHoldWidth), parent.width)
                    height: Math.max(Math.min(224, root.launcherHoldHeight), parent.height)
                    active: root.launcherHere || root.launcherClosing
                    sourceComponent: launcherComponent
                    z: 20
                    property real presence: root.launcherHere ? 1 : 0
                    opacity: presence
                    Behavior on presence {
                        enabled: !root.launcherHere
                        NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut }
                    }
                    transform: Translate {
                        y: -root.inward * Theme.gap * (1 - launcherLoader.opacity)
                    }
                }
            }

            // Dashboard, Settings, notifications, clipboard and power are content
            // of this island, not windows. The loader keeps its final size while
            // the card springs around it, so the surface is revealed by the notch
            // rather than squeezed into it.
            CanvasButton {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spaceXSmall
                z: 40
                opacity: Motion.reveal(root.criticalInset, 0, Theme.controlHeight)
                visible: opacity > 0
                enabled: root.criticalInPanel
                destructive: true
                glyph: "\uf071"
                text: IslandState.criticalQueue.length > 1
                    ? IslandState.criticalQueue.length + " critical notifications" : "Critical notification"
                onClicked: {
                    if (root.surfaceKind === "notifications")
                        Ui.closeNotifications();
                    else
                        Ui.openNotifications(root.screenName);
                }
            }

            Item {
                id: surfaceClip
                anchors.fill: parent
                anchors.margins: 1
                anchors.bottomMargin: 1 + root.criticalInset
                clip: true
                visible: root.surfaceMounted && !root.launcherHere

                Item {
                    id: surfaceBody
                    readonly property bool dashboard: root.surfaceKind === "dashboard"
                    readonly property bool fixedSize: dashboard || (root.surfaceKind === "settings" && Ui.settingsTab === "device")
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Conditional opposing anchors can briefly be active together
                    // during an edge change and overwrite the loader's height.
                    y: root.bottomEdge ? parent.height - height : 0
                    // Keep the opening layout readable until the card clears its minimum.
                    width: fixedSize ? Math.max(1, Math.min(root.surfacePreferredWidth, root.screenWidth - 48) - 2)
                        : Math.max(Math.min(548, root.surfacePreferredWidth, root.screenWidth - 48), parent.width)
                    height: fixedSize ? Math.max(1, Math.min(root.surfacePreferredHeight, root.screenHeight - 24 - root.criticalInset) - 2)
                        : Math.max(Math.min(204, root.surfacePreferredHeight), parent.height)
                    z: 30
                    property real presence: root.surfaceHere ? 1 : 0
                    opacity: presence

                    transform: Translate {
                        y: -root.inward * Theme.gap * (1 - surfaceBody.opacity)
                    }

                    Behavior on presence {
                        enabled: !root.surfaceHere
                        NumberAnimation { duration: Motion.contentOut; easing.type: Motion.easeOut }
                    }

                    Loader {
                        id: surfaceLoader
                        anchors.fill: parent
                        active: root.surfaceMounted
                        enabled: root.surfaceHere && (!surfaceBody.dashboard || root.dashboardControlsReady)
                        sourceComponent: {
                            switch (root.surfaceKind) {
                            case "settings": return settingsComponent;
                            case "notifications": return notificationsComponent;
                            case "clipboard": return clipboardComponent;
                            case "power": return powerComponent;
                            case "dashboard": return dashboardComponent;
                            case "calendar": return calendarComponent;
                            default: return null;
                            }
                        }
                    }
                }

                Binding {
                    target: surfaceLoader.item
                    property: "screenName"
                    value: root.screenName
                    when: surfaceLoader.item !== null
                }
            }
        }
    }

    Component {
        id: launcherComponent
        Launcher {}
    }

    Component { id: dashboardComponent; IslandDashboard {} }
    Component { id: calendarComponent; CalendarPlanner {} }
    DevicePageCache {
        id: cachedDevicePage
        parking: root.contentItem
        animateIdle: !silhouette.moving && !root.surfaceClosing && !root.changingEdge
        prewarm: root.visible && root.focused && !Lock.active && !root.surfaceMounted && Ui.settingsTab === "device"
        initialSize: {
            const width = Math.min(1104, root.screenWidth - 48) - 2;
            const rail = Math.min(208, Math.max(120, width * 0.29));
            const height = Math.min(650, root.screenHeight - 24) - 2;
            return Qt.size(Math.max(1, width - rail - 2 * Theme.spaceLarge),
                Math.max(1, height - Theme.spaceMedium - Theme.controlHeight - 2 * Theme.spaceLarge));
        }
        host: root.surfaceKind === "settings" ? surfaceLoader.item?.devicePageHost ?? null : null
    }

    Component { id: settingsComponent; Settings { deviceCache: cachedDevicePage } }
    Component { id: notificationsComponent; NotificationCenter {} }
    Component { id: clipboardComponent; Clipboard {} }
    Component { id: powerComponent; PowerMenu {} }

    // A small, quiet interactive glyph used by peek and media.
    component GlyphButton: Item {
        id: button

        property string glyph: ""
        property color tint: Theme.m3OnSurfaceVariant
        property bool badge: false
        property bool selected: false
        readonly property color foreground: selected || buttonHover.hovered
            ? Theme.m3OnSecondaryContainer : tint
        property string actionName: ""
        signal clicked()

        implicitWidth: 30
        implicitHeight: Math.max(1, Math.min(28, Theme.barHeight - 2 * Theme.spaceXSmall))
        opacity: enabled ? 1 : 0.35

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: parent.height
            radius: glyphAction.pressed ? Theme.radiusSm : height / 2
            color: button.selected || buttonHover.hovered || glyphAction.activeFocus
                ? Qt.alpha(Theme.m3SecondaryContainer, buttonHover.hovered ? 0.96 : 0.70) : "transparent"
            scale: glyphAction.pressed ? Motion.pressedScale : 1
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Behavior on radius { NumberAnimation { duration: Motion.normal; easing.type: Motion.easeOut } }
            Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.easeOut } }
        }

        Text {
            anchors.centerIn: parent
            text: button.glyph
            color: button.foreground
            font.family: Theme.iconFont
            font.pixelSize: Theme.captionSize

            Behavior on color { ColorAnimation { duration: Motion.fast } }
        }

        Squircle {
            visible: button.badge
            width: 4
            height: 4
            radius: 2
            color: Theme.m3Primary
            anchors {
                top: parent.top
                right: parent.right
                topMargin: 1
                rightMargin: 0
            }
        }

        HoverHandler {
            id: buttonHover
            cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        TouchArea {
            id: glyphAction
            anchors.fill: parent
            enabled: button.enabled
            actionName: button.actionName
            onKeyboardActivated: button.clicked()
            onClicked: button.clicked()
        }
    }
}
