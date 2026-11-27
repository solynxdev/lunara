import fcntl
import json
import os
from pathlib import Path
import select
import shlex
import shutil
import subprocess
import sys
import time


def process_identity(pid: int) -> str:
    try:
        status = Path(f"/proc/{pid}/stat").read_text().rpartition(")")[2].split()
    except FileNotFoundError:
        return ""
    return "" if status[0] in ("Z", "X") else f"{pid} {status[19]}"


def instance_owner(runtime: Path, claimant: int | None = None) -> int | None:
    with (runtime / "lunara-instance.lock").open("a+") as state:
        fcntl.flock(state, fcntl.LOCK_EX)
        state.seek(0)
        owner = state.read().strip()
        if owner:
            pid = int(owner.split()[0])
            if process_identity(pid) == owner:
                return pid
        if claimant is not None:
            identity = process_identity(claimant)
            if identity:
                state.seek(0)
                state.truncate()
                state.write(identity + "\n")
                return claimant
        return None


def registered_instances(quickshell: str, shell_path: str, runtime: Path) -> set[int]:
    listing = subprocess.check_output(
        [quickshell, "--no-color", "-p", shell_path, "list", "--json", "--any-display"], text=True
    )
    instances = [] if listing.startswith("No running instances") else json.loads(listing)
    pids = {instance["pid"] for instance in instances}
    owner = instance_owner(runtime)
    if owner is not None:
        pids.add(owner)
    return pids


def stop_instances(pids: set[int], quickshell: str, shell_path: str) -> None:
    polling = select.poll()
    handles: dict[int, int] = {}
    try:
        for pid in pids:
            try:
                descriptor = os.pidfd_open(pid)
            except ProcessLookupError:
                continue
            handles[descriptor] = pid
            polling.register(descriptor, select.POLLIN)
            result = subprocess.run(
                [quickshell, "--no-color", "-p", shell_path, "ipc", "--pid", str(pid),
                 "call", "lunara", "requestStop"],
                capture_output=True, text=True, timeout=3
            )
            if result.stdout.strip() != "stopping":
                if polling.poll(0):
                    continue
                if result.stdout.strip() == "locked":
                    raise RuntimeError("Unlock the session before stopping or restarting Lunara.")
                raise RuntimeError("Lunara did not confirm it can stop safely.")

        waiting = set(handles)
        deadline = time.monotonic() + 10
        while waiting:
            timeout = int(max(0, deadline - time.monotonic()) * 1000)
            exited = polling.poll(timeout)
            if not exited:
                remaining = ", ".join(str(handles[descriptor]) for descriptor in waiting)
                raise RuntimeError(f"Timed out waiting for Quickshell to exit (PID {remaining}).")
            for descriptor, _ in exited:
                waiting.discard(descriptor)
                polling.unregister(descriptor)
    finally:
        for descriptor in handles:
            os.close(descriptor)


def manage(action: str, quickshell: str, shell_path: str, runtime: Path) -> None:
    with (runtime / "lunara-command.lock").open("a") as command_lock:
        fcntl.flock(command_lock, fcntl.LOCK_EX)
        pids = registered_instances(quickshell, shell_path, runtime)
        if action == "start" and pids:
            return
        restricted = action != "stop" and any(
            line.split() == ["NoNewPrivs:", "1"]
            for line in Path("/proc/self/status").read_text().splitlines()
        )
        if restricted:
            if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
                raise RuntimeError("Start Lunara from your Hyprland session so PAM can authenticate.")
            subprocess.run(["hyprctl", "version"], check=True, stdout=subprocess.DEVNULL, timeout=5)
        if action in ("stop", "restart"):
            stop_instances(pids, quickshell, shell_path)
        if action == "stop":
            return
        command = [quickshell, "-n", "-d", "-p", shell_path]
        if restricted:
            command[0] = shutil.which(quickshell) or quickshell
            invocation = json.dumps(shlex.join(command), ensure_ascii=False)
            reply = subprocess.check_output(
                ["hyprctl", "dispatch", f"hl.dsp.exec_cmd({invocation})"], text=True, timeout=5
            )
            if reply.strip() != "ok":
                raise RuntimeError(f"Hyprland could not start Lunara: {reply.strip()}")
        else:
            subprocess.run(command, check=True)
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            owner = instance_owner(runtime)
            if owner is not None:
                ready = subprocess.run(
                    [quickshell, "--no-color", "-p", shell_path, "ipc", "--pid", str(owner), "show"],
                    capture_output=True, text=True, timeout=max(0.1, deadline - time.monotonic())
                )
                if ready.returncode == 0 and "target lunara" in ready.stdout.splitlines():
                    return
            time.sleep(0.05)
        raise RuntimeError("Timed out waiting for Lunara to start.")


def main() -> int:
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
    action = sys.argv[1]
    if action == "claim":
        claimant = int(sys.argv[2])
        return 0 if instance_owner(runtime, claimant) == claimant else 2
    manage(action, sys.argv[2], sys.argv[3], runtime)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        print(f"lunara: {error}", file=sys.stderr)
        sys.exit(1)
