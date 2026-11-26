pragma Singleton
import Quickshell
import ".."
import Quickshell.Io
import QtQuick

// Editable Hyprland keybinds for Lunara's settings surface.
//
// Hyprland 0.57 reads Lua only, so runtime rebinding means writing a small
// module that Hyprland requires after every bind (`config/keybinds.local.lua`)
// and reloading the compositor. The original bind definitions register their
// dispatchers in `_G.LunaraBinds`, so this module never duplicates an action:
// it unbinds the old combo and rebinds the registered dispatcher.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string luaPath: home + "/.config/hypr/config/keybinds.local.lua"

    // Canonical combo strings match the ones passed to hl.bind in keybinds.lua.
    readonly property var binds: [
        { id: "launcher", label: "Launcher", desc: "Open or close the search surface", combo: "SUPER + SPACE" },
        { id: "terminal", label: "Terminal", desc: "Launch the configured terminal", combo: "SUPER + E" },
        { id: "browser", label: "Browser", desc: "Launch the configured browser", combo: "SUPER + A" },
        { id: "editor", label: "Editor", desc: "Launch the configured editor", combo: "SUPER + C" },
        { id: "files", label: "File manager", desc: "Launch the configured file manager", combo: "SUPER + W" },
        { id: "audio", label: "Audio controls", desc: "Open the audio mixer", combo: "SUPER + ALT + V" },
        { id: "clipboard", label: "Clipboard history", desc: "Pick from cliphist history", combo: "SUPER + V" },
        { id: "lock", label: "Lock screen", desc: "Lock the current session", combo: "SUPER + L" },
        { id: "suspend", label: "Suspend", desc: "Suspend the machine", combo: "SUPER + SHIFT + L" },
        { id: "screenshot", label: "Screenshot region", desc: "Select an area and copy it", combo: "Print" },
        { id: "screenshot-screen", label: "Screenshot screen", desc: "Copy the focused monitor", combo: "SUPER + Print" },
        { id: "group-toggle", label: "Toggle window group", desc: "Group or ungroup the active window", combo: "SUPER + Comma" },
        { id: "group-lock", label: "Lock window group", desc: "Pin the group membership", combo: "SUPER + SHIFT + Comma" }
    ]

    // Persisted overrides, keyed by bind id. Values are canonical combos.
    readonly property var overrides: {
        try {
            const parsed = JSON.parse(Config.keybinds || "{}");
            return (parsed && typeof parsed === "object") ? parsed : ({});
        } catch (error) {
            return ({});
        }
    }

    // Binds currently registered by the compositor, for conflict checks.
    property var systemBinds: []
    property string status: ""
    property bool applying: false

    function defaultCombo(id) {
        for (let i = 0; i < binds.length; i++) {
            if (binds[i].id === id)
                return binds[i].combo;
        }
        return "";
    }

    function labelFor(id) {
        for (let i = 0; i < binds.length; i++) {
            if (binds[i].id === id)
                return binds[i].label;
        }
        return id;
    }

    function current(id) {
        const custom = overrides[id];
        return custom ? String(custom) : defaultCombo(id);
    }

    function isCustom(id) {
        return overrides[id] !== undefined && overrides[id] !== defaultCombo(id);
    }

    // Compare combos by modifier set and key, not by spelling order.
    function normalize(combo) {
        const parts = String(combo || "").split("+").map((part) => part.trim().toUpperCase());
        const mods = [];
        let key = "";
        const order = ["SUPER", "CTRL", "ALT", "SHIFT"];
        for (let i = 0; i < parts.length; i++) {
            if (order.indexOf(parts[i]) >= 0)
                mods.push(parts[i]);
            else
                key = parts[i];
        }
        mods.sort((a, b) => order.indexOf(a) - order.indexOf(b));
        return (mods.length ? mods.join(" + ") + " + " : "") + key;
    }

    function display(combo) {
        return String(combo || "").split(" + ").map((part) => {
            const upper = part.toUpperCase();
            if (upper === "SUPER") return "Super";
            if (upper === "CTRL") return "Ctrl";
            if (upper === "ALT") return "Alt";
            if (upper === "SHIFT") return "Shift";
            if (upper === "PAGE_UP") return "Page Up";
            if (upper === "PAGE_DOWN") return "Page Down";
            // Preserve Hyprland's capitalised names for single keys.
            return part.length === 1 ? part : part.charAt(0).toUpperCase() + part.slice(1).toLowerCase();
        }).join(" + ");
    }

    // Returns the label of the bind already using `combo`, or "".
    function conflict(id, combo) {
        if (!combo)
            return "";
        const wanted = normalize(combo);
        for (let i = 0; i < binds.length; i++) {
            const other = binds[i];
            if (other.id === id)
                continue;
            if (normalize(current(other.id)) === wanted)
                return other.label;
        }
        const old = normalize(current(id));
        for (let i = 0; i < systemBinds.length; i++) {
            const entry = systemBinds[i];
            if (entry.combo === old)
                continue;
            if (entry.combo === wanted)
                return entry.label || "another Hyprland bind";
        }
        return "";
    }

    function setBinding(id, combo) {
        const next = Object.assign({}, overrides);
        if (normalize(combo) === normalize(defaultCombo(id)))
            delete next[id];
        else
            next[id] = combo;
        Config.setValue("keybinds", JSON.stringify(next));
        apply(next);
    }

    function resetBinding(id) {
        const next = Object.assign({}, overrides);
        delete next[id];
        Config.setValue("keybinds", JSON.stringify(next));
        apply(next);
    }

    function resetAll() {
        Config.setValue("keybinds", "{}");
        apply({});
    }

    // `edits` is passed explicitly: Config.adapter updates its binding on the
    // next event loop turn, so reading Config.keybinds right after setValue()
    // would still see the previous object and write stale overrides.
    function luaSource(edits) {
        const map = edits || overrides;
        const ids = Object.keys(map).sort();
        const lines = [
            "-- Generated by Lunara (Settings > Keybinds).",
            "-- Do not edit by hand; changes are overwritten on the next apply.",
            "local M = _G.LunaraBinds or {}",
            "local edits = {"
        ];
        for (let i = 0; i < ids.length; i++) {
            lines.push("    [" + JSON.stringify(ids[i]) + "] = "
                + JSON.stringify(String(map[ids[i]])) + ",");
        }
        lines.push("}");
        lines.push("-- Unbind every edited id first so two binds may trade keys.");
        lines.push("for id, _ in pairs(edits) do");
        lines.push("    local A = M[id]");
        lines.push("    if A then hl.unbind(A.combo) end");
        lines.push("end");
        lines.push("for id, combo in pairs(edits) do");
        lines.push("    local A = M[id]");
        lines.push("    if A then hl.bind(combo, A.action, A.opts) end");
        lines.push("end");
        return lines.join("\n") + "\n";
    }

    // Write the module without reloading. Used at startup so the file always
    // matches the config even if the user edited config.json directly.
    function syncFile() {
        writeProcess.payload = luaSource(overrides);
        writeProcess.reloadAfter = false;
        writeProcess.running = true;
    }

    // Rapid edits during a write are coalesced: the newest edit wins and is
    // applied after the current reload finishes.
    property var queued: null

    function apply(edits) {
        const map = edits || overrides;
        if (writeProcess.running || reloadProcess.running) {
            queued = map;
            return;
        }
        applying = true;
        status = "Applying…";
        writeProcess.payload = luaSource(map);
        writeProcess.reloadAfter = true;
        writeProcess.running = true;
    }

    function finish() {
        if (root.queued !== null) {
            const next = root.queued;
            root.queued = null;
            root.apply(next);
        }
    }

    function refresh() {
        if (bindsProcess.running)
            return;
        bindsProcess.running = true;
    }

    function parseBinds(raw) {
        let parsed = [];
        try {
            parsed = JSON.parse(raw);
        } catch (error) {
            return;
        }
        if (!Array.isArray(parsed))
            return;
        const order = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]];
        const out = [];
        for (let i = 0; i < parsed.length; i++) {
            const entry = parsed[i];
            if (!entry || !entry.key)
                continue;
            const mods = [];
            for (let m = 0; m < order.length; m++) {
                if ((entry.modmask & order[m][0]) !== 0)
                    mods.push(order[m][1]);
            }
            const combo = mods.length ? mods.join(" + ") + " + " + entry.key : String(entry.key);
            out.push({ combo: normalize(combo), label: entry.description || "" });
        }
        systemBinds = out;
    }

    Component.onCompleted: {
        syncFile();
        refresh();
    }

    Process {
        id: writeProcess
        property string payload: ""
        property bool reloadAfter: false
        command: ["python3", "-c",
            "import sys; open(sys.argv[1], 'w').write(sys.argv[2])",
            root.luaPath, writeProcess.payload]
        onExited: (code) => {
            if (code !== 0) {
                root.applying = false;
                root.status = "Could not write " + root.luaPath;
                root.queued = null;
                return;
            }
            // Startup sync is silent: the file on disk should match the config,
            // but nothing has been "applied" from the user's point of view.
            if (!writeProcess.reloadAfter) {
                root.status = "";
                root.finish();
                return;
            }
            reloadProcess.running = true;
        }
    }

    Process {
        id: reloadProcess
        command: ["hyprctl", "reload"]
        onExited: (code) => {
            root.applying = false;
            root.status = code === 0
                ? "Applied · Hyprland reloaded"
                : "hyprctl reload failed (exit " + code + ")";
            root.refresh();
            root.finish();
        }
    }

    Process {
        id: bindsProcess
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: root.parseBinds(text)
        }
    }
}
