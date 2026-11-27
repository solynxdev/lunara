pragma Singleton
import Quickshell
import ".."
import Quickshell.Io
import Quickshell.Services.Pam
import QtQuick

// Session lock state and PAM authentication.
//
// shell.qml owns the WlSessionLock (it needs the root scope) and mirrors the
// compositor's locked state here. Every monitor's lock surface reads the same
// password/error state, so typing appears on all screens and only one PAM
// conversation runs.
//
// The PAM service is "vlock", the minimal pam_unix stack Arch ships for screen
// locking: no faillock counter, no session side effects, and it works without
// installing a service file as root. Wrong passwords are rate-limited here.
Singleton {
    id: root

    property bool active: false
    property bool secure: false

    // Set between a successful PAM result and the compositor release, so the
    // view can play its exit while the surface is still mapped.
    property bool unlocking: false
    property bool capsLock: false

    property string password: ""
    property bool busy: false
    property bool failed: false
    property string message: ""
    property int attempts: 0
    property double cooldownUntil: 0
    property int cooldownTick: 0

    readonly property bool cooling: {
        const tick = root.cooldownTick;
        return root.active && Date.now() < root.cooldownUntil;
    }
    readonly property string userName: Quickshell.env("USER") || "user"
    readonly property bool fieldEnabled: root.active && !root.unlocking && !root.busy
        && !root.cooling

    signal unlockSucceeded()

    function lock() {
        if (root.active)
            return;
        root.reset();
        Ui.sessionError = "";
        root.active = true;
        root.refreshCaps();
    }

    function reset() {
        root.password = "";
        root.busy = false;
        root.failed = false;
        root.message = "";
        root.attempts = 0;
        root.cooldownUntil = 0;
        root.cooldownTick++;
        root.unlocking = false;
        root.capsLock = false;
        unlockTimer.stop();
        if (pam.active)
            pam.abort();
    }


    function refreshCaps() {
        if (capsProcess.running)
            return;
        capsProcess.running = true;
    }

    function parseCaps(text) {
        try {
            const data = JSON.parse(text);
            const keyboards = data?.keyboards || [];
            const keyboard = keyboards.find(device => device.main) || keyboards[0];
            if (keyboard)
                root.capsLock = keyboard.capsLock === true;
        } catch (error) {
            // A failed query just leaves the hint hidden.
        }
    }

    Timer {
        id: capsRefresh
        interval: Motion.instant
        onTriggered: {
            if (capsProcess.running)
                restart();
            else
                root.refreshCaps();
        }
    }

    function noteKey(key) {
        if (key === Qt.Key_CapsLock)
            capsRefresh.restart();
    }

    // The compositor released the lock without our success path (session end,
    // logind unlock). Never leave the shell thinking it is still locked.
    function forceStop() {
        if (!root.active)
            return;
        root.active = false;
        root.reset();
    }

    function submit() {
        if (!root.active || root.busy || root.unlocking || root.password.length === 0)
            return;
        if (root.cooling) {
            root.message = "Wait a moment before trying again.";
            return;
        }
        root.busy = true;
        root.failed = false;
        root.message = "";
        if (pam.active)
            pam.abort();
        if (!pam.start())
            root.registerFailure("Authentication is unavailable.");
    }

    function registerFailure(text) {
        root.busy = false;
        root.message = text;
        root.failed = true;
        root.attempts += 1;
        root.password = "";
        if (root.attempts >= 3)
            root.cooldownUntil = Date.now() + (root.attempts >= 6 ? 5000 : 1500);
        root.cooldownTick++;
    }

    // Keep `active` true for one exit beat so every surface fades together.
    // The timer is a watchdog: if the view never finishes, release anyway.
    function handleSuccess() {
        if (!root.active || root.unlocking)
            return;
        root.busy = false;
        root.failed = false;
        root.message = "";
        root.unlocking = true;
        unlockTimer.restart();
    }

    function completeUnlock() {
        unlockTimer.stop();
        if (!root.active) {
            root.unlocking = false;
            return;
        }
        root.active = false;
        root.unlocking = false;
        root.unlockSucceeded();
        root.reset();
    }

    Timer {
        id: unlockTimer
        interval: Motion.lockUnlock
        onTriggered: root.completeUnlock()
    }

    Process {
        id: capsProcess
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: root.parseCaps(text)
        }
    }

    // Cool-down countdown needs a heartbeat: Date.now() alone is not reactive.
    Timer {
        interval: 200
        repeat: true
        running: root.cooling
        onTriggered: root.cooldownTick++
    }

    PamContext {
        id: pam
        config: "vlock"

        onPamMessage: {
            if (root.busy && pam.responseRequired && !pam.responseVisible)
                pam.respond(root.password);
            else if (root.busy && pam.responseRequired) {
                root.registerFailure("Authentication requires an unsupported prompt.");
                pam.abort();
            }
        }

        onCompleted: (result) => {
            if (!root.active || !root.busy)
                return;
            if (result === PamResult.Success) {
                root.handleSuccess();
                return;
            }
            if (result === PamResult.MaxTries) {
                root.registerFailure("Too many attempts. Wait a moment.");
                return;
            }
            if (result === PamResult.Error) {
                root.registerFailure("Authentication is unavailable.");
                return;
            }
            root.registerFailure("Incorrect password. Try again.");
        }

    }
}
