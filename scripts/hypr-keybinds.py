#!/usr/bin/env python3
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
import uuid

from lunara_paths import CONFIG_DIR, CONFIG_HOME

MARKER = "-- Lunara managed keybindings"
MODS = {64: "SUPER", 4: "CTRL", 8: "ALT", 1: "SHIFT", 2: "CAPS", 16: "MOD2", 32: "MOD3", 128: "MOD5"}
FLAGS = {"locked": "locked", "release": "release", "repeat": "repeating", "mouse": "mouse",
         "longPress": "long_press", "non_consuming": "non_consuming", "auto_consuming": "auto_consuming",
         "allow_input_capture": "allow_input_capture", "dont_inhibit": "dont_inhibit", "transparent": "transparent",
         "ignore_mods": "ignore_mods", "submap_universal": "submap_universal"}
KINDS = {"app", "command", "dispatcher", "shortcut", "submap", "lua", "sequence"}
KEY = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_:.@/<>-]*")
MODE = re.compile(r"[A-Za-z0-9_.-]{1,80}")


def hypr(*args):
    proc = subprocess.run(["hyprctl", *args], text=True, capture_output=True, check=True, timeout=8)
    return proc.stdout


def config_path():
    if path := os.getenv("HYPRLAND_CONFIG"):
        return Path(path).expanduser().resolve()
    try:
        instance = next(item for item in json.loads(hypr("-j", "instances"))
                        if item["instance"] == os.getenv("HYPRLAND_INSTANCE_SIGNATURE"))
        argv = Path(f"/proc/{instance['pid']}/cmdline").read_bytes().decode().split("\0")
        for i, arg in enumerate(argv):
            if arg in ("--config", "-c") and argv[i + 1]:
                path = Path(argv[i + 1]).expanduser()
            elif arg.startswith("--config="):
                path = Path(arg.partition("=")[2]).expanduser()
            else:
                continue
            return (Path(f"/proc/{instance['pid']}/cwd") / path).resolve()
    except (StopIteration, KeyError, IndexError, OSError, ValueError, subprocess.SubprocessError):
        pass
    directory = CONFIG_HOME / "hypr"
    lua = directory / "hyprland.lua"
    return (lua if lua.exists() else directory / "hyprland.conf").resolve()


def quote(value):
    return '"' + ''.join(
        '\\' + c if c in {'"', '\\'} else f"\\{ord(c):03d}" if ord(c) < 32 or ord(c) == 127 else c
        for c in str(value)
    ) + '"'


def combo(value):
    parts = [part.strip() for part in value.split("+")]
    aliases = {"CONTROL": "CTRL", "META": "SUPER", "MOD4": "SUPER", "MOD1": "ALT"}
    modifiers = [aliases.get(mod.upper(), mod.upper()) for mod in parts[:-1]]
    if any(mod not in MODS.values() for mod in modifiers) or not KEY.fullmatch(parts[-1]):
        raise ValueError("Use a shortcut such as SUPER + D or CTRL + F5.")
    return " + ".join([*(mod for mod in MODS.values() if mod in modifiers), parts[-1].upper()])


def scope(value):
    if value in ("", "reset"):
        return ""
    if not MODE.fullmatch(value):
        raise ValueError("Submap names may contain letters, numbers, dots, underscores and hyphens.")
    return value


def key_id(chord, mode):
    return (chord, mode)


def from_runtime():
    rows = []
    for row in json.loads(hypr("-j", "binds")):
        key = row.get("key") or (f"code:{row['keycode']}" if row.get("keycode") else "")
        if not key:
            continue
        mods = [name for bit, name in MODS.items() if row.get("modmask", 0) & bit]
        try:
            chord = combo(" + ".join([*mods, key]))
        except ValueError:
            continue
        rows.append({"combo": chord, "nativeCombo": " + ".join([*mods, key]), "mode": scope(row.get("submap") or ""),
                     "description": row.get("description", ""),
                     "dispatcher": row.get("dispatcher", ""), "arg": row.get("arg", ""),
                     "flags": {name: True for source, name in FLAGS.items()
                               if row.get(source) is True or row.get(source) == "true"}})
    return rows


def source_index(entry):
    """Index literal binds; the compositor provides the evaluated list for loops and helper functions."""
    answers = {}
    bind = re.compile(r'''(?:\bhl\.bind\s*\(\s*|\bkeybind\s*\([^,]+,\s*)["']([^"']+)["']''')
    for path in sorted(entry.parent.rglob("*.lua")):
        if path.is_symlink():
            continue
        try:
            if path.stat().st_size > 1024 * 1024:
                continue
            for line_no, line in enumerate(path.read_text(errors="replace").splitlines(), 1):
                match = bind.search(line.split("--", 1)[0])
                if match:
                    try:
                        chord = combo(match[1])
                    except ValueError:
                        continue
                    source = {"path": str(path), "line": line_no, "text": line.strip()}
                    literal = re.search(r'hl\.dsp\.exec_cmd\(("(?:[^"\\]|\\.)*")\)', line)
                    if literal:
                        try:
                            source["command"] = json.loads(literal[1])
                        except ValueError:
                            pass
                    answers.setdefault(chord, source)
        except OSError:
            continue
    return answers


def profile_paths(entry):
    identity = hashlib.sha256(os.fsencode(entry)).hexdigest()[:12]
    return (CONFIG_DIR / f"hypr-keybinds-{identity}.json", CONFIG_DIR / f"hypr-keybinds-{identity}.lua")


def read_store(path):
    if not path.exists():
        return {}
    saved = json.loads(path.read_text())
    if not isinstance(saved, dict):
        raise ValueError("The managed bindings file must contain an object.")
    return saved


def snapshot(entry):
    saved = read_store(profile_paths(entry)[0])
    try:
        rows = from_runtime()
        online = True
    except (OSError, ValueError, subprocess.SubprocessError):
        rows, online = [], False
    source = source_index(entry) if entry.exists() else {}
    managed_keys = {key_id(row["combo"], row["mode"]) for row in saved.values()}
    counts = Counter(key_id(row["combo"], row["mode"]) for row in rows)
    existing = []
    for row in rows:
        key = key_id(row["combo"], row["mode"])
        if key in managed_keys:
            continue
        existing.append({**row, "source": source.get(row["combo"]), "duplicates": counts[key]})
    return {"path": str(entry), "online": online, "writable": entry.is_file() and entry.suffix == ".lua",
            "existing": existing, "managed": list(saved.values())}


def action(row):
    p = quote(row["value"])
    match row["kind"]:
        case "app":
            return "hl.dsp.exec_cmd(" + quote(shlex.join([str(Path(__file__).with_name("lunara").resolve()), "launch-app", row["value"]])) + ")"
        case "command":
            return "hl.dsp.exec_cmd(" + p + ")"
        case "shortcut":
            chord = combo(row["value"]).split(" + ")
            mods = " ".join(chord[:-1])
            target = ", window = " + quote(row["target"]) if row.get("target") else ""
            return "hl.dsp.send_shortcut({ mods = " + quote(mods) + ", key = " + quote(chord[-1]) + target + " })"
        case "submap":
            return "hl.dsp.submap(" + quote(scope(row["value"]) or "reset") + ")"
        case "dispatcher":
            if not re.fullmatch(r"hl\.dsp(?:\.[a-zA-Z_][a-zA-Z0-9_]*)+\s*\([\s\S]*\)", row["value"]):
                raise ValueError("Enter an hl.dsp dispatcher expression, such as hl.dsp.window.close().")
            return "(function() return " + row["value"] + " end)()"
        case "sequence":
            steps = [line.strip() for line in row["value"].splitlines() if line.strip()]
            if not steps or any(not line.startswith("hl.dsp.") for line in steps):
                raise ValueError("Enter one hl.dsp dispatcher expression per line.")
            return "function()\n" + "\n".join("    hl.dispatch(" + step + ")" for step in steps) + "\nend"
        case "lua":
            return "function()\n" + row["value"] + "\nend"
    raise ValueError("Unknown action type.")


def module_text(saved):
    replacements, bindings = {}, {}
    for row in saved.values():
        if original := row.get("original"):
            replacements.setdefault(original["mode"], []).append("hl.unbind(" + quote(original.get("nativeCombo", original["combo"])) + ")")
        options = {**row.get("flags", {}), "description": row["name"]}
        args = ", ".join(key + " = " + ("true" if value is True else quote(value))
                         for key, value in options.items() if key in FLAGS.values() or key == "description")
        binding = f'hl.bind({quote(row["combo"])}, {action(row)}, {{ {args} }})'
        bindings.setdefault(row["mode"], []).append(binding)
    lines = [MARKER]
    for mode in sorted(replacements.keys() | bindings.keys()):
        group = replacements.get(mode, []) + bindings.get(mode, [])
        if mode:
            lines.append(f'hl.define_submap({quote(mode)}, function()')
            lines.extend("    " + line.replace("\n", "\n    ") for line in group)
            lines.append("end)")
        else:
            lines.extend(group)
    return "\n".join(lines) + "\n"


def atomic(path, text):
    before = path.stat().st_mode & 0o777 if path.exists() else 0o600
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=path.parent, delete=False) as file:
        temp = Path(file.name)
        try:
            os.fchmod(file.fileno(), before)
            file.write(text)
            file.flush()
            os.fsync(file.fileno())
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)


def validate_lua(source):
    if shutil.which("luac"):
        proc = subprocess.run(["luac", "-p", "-"], input=source, text=True, capture_output=True, timeout=5)
        if proc.returncode:
            raise ValueError(proc.stderr.strip())


def apply(entry, operation, data):
    if entry.suffix != ".lua" or not entry.is_file():
        raise ValueError("An active Hyprland Lua entry file is required.")
    store, binding_file = profile_paths(entry)
    saved = read_store(store)
    current = from_runtime()
    edit_id = data.get("id")
    applied_id = ""
    if operation == "delete":
        if edit_id not in saved:
            raise ValueError("Select a Lunara-managed shortcut to remove.")
        del saved[edit_id]
    else:
        chord = combo(str(data.get("combo", "")))
        mode = scope(str(data.get("mode", "")))
        value = str(data.get("value", "")).strip()
        name = str(data.get("name", "")).strip() or chord
        kind = data.get("kind")
        if not value or kind not in KINDS:
            raise ValueError("Choose an action and supply its value.")
        if kind == "app" and not re.fullmatch(r"[A-Za-z0-9_.-]+", value):
            raise ValueError("Choose an installed app.")
        previous = saved.get(edit_id, {})
        original = previous.get("original")
        if not edit_id and data.get("original"):
            candidate = data["original"]
            old = key_id(combo(candidate["combo"]), scope(candidate["mode"]))
            found = [row for row in current if key_id(row["combo"], row["mode"]) == old]
            if len(found) != 1:
                raise ValueError("This shortcut has multiple actions or changed outside Lunara. Edit the source file to preserve those actions.")
            original = {"combo": old[0], "mode": old[1], "nativeCombo": found[0]["nativeCombo"]}
            previous = found[0]
        elif edit_id and edit_id not in saved:
            raise ValueError("This shortcut changed outside Lunara. Refresh the list.")
        reserved = {key_id(row["combo"], row["mode"]) for key, row in saved.items() if key != edit_id}
        occupied = {key_id(row["combo"], row["mode"]) for row in current}
        if previous:
            occupied.discard(key_id(previous["combo"], previous["mode"]))
        # The original is hidden until the replacement is removed.
        if original:
            occupied.discard(key_id(original["combo"], original["mode"]))
        if key_id(chord, mode) in reserved | occupied:
            raise ValueError("That shortcut is already assigned in this submap.")
        target = str(data.get("target", "")).strip()
        identity = edit_id or uuid.uuid4().hex
        applied_id = identity
        saved[identity] = {"id": identity, "combo": chord, "mode": mode, "name": name,
                           "kind": kind, "value": value, "target": target, "original": original,
                           "flags": previous.get("flags", {})}

    module = module_text(saved)
    config = entry.read_text()
    hook = MARKER + "\ndofile(" + quote(str(binding_file)) + ")"
    entry_text = config if hook in config else config.rstrip() + "\n\n" + hook + "\n"
    validate_lua(module)
    validate_lua(entry_text)
    before = {path: path.read_text() if path.exists() else None for path in (entry, binding_file, store)}
    old_errors = hypr("configerrors").strip()
    try:
        atomic(binding_file, module)
        if entry_text != config:
            atomic(entry, entry_text)
        hypr("reload", "config-only")
        new_errors = hypr("configerrors").strip()
        if new_errors and new_errors != old_errors:
            raise ValueError(new_errors)
        registered = from_runtime()
        applied = Counter(key_id(row["combo"], row["mode"]) for row in registered)
        described = {(row["combo"], row["mode"], row["description"]) for row in registered}
        for row in saved.values():
            key = key_id(row["combo"], row["mode"])
            if applied[key] != 1 or (*key, row["name"]) not in described:
                raise ValueError("Hyprland did not register the edited shortcuts.")
            if original := row.get("original"):
                old = key_id(original["combo"], original["mode"])
                if old != key and applied[old]:
                    raise ValueError("Hyprland did not remove the original shortcut.")
        atomic(store, json.dumps(saved, ensure_ascii=False, indent=2) + "\n")
    except (OSError, ValueError, subprocess.SubprocessError):
        for path, old in before.items():
            if old is None:
                path.unlink(missing_ok=True)
            elif not path.exists() or path.read_text() != old:
                atomic(path, old)
        hypr("reload", "config-only")
        raise
    return applied_id


def main():
    operation = sys.argv[1]
    data = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
    entry = config_path()
    applied_id = ""
    if operation != "list":
        CONFIG_DIR.mkdir(parents=True, exist_ok=True)
        with (CONFIG_DIR / "hypr-keybinds.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            applied_id = apply(entry, operation, data)
    result = snapshot(entry)
    result["applied"] = applied_id
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
