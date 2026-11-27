from pathlib import Path
import json
import shutil
import subprocess
import sys


def temperature():
    for sensor in Path("/sys/class/hwmon").glob("hwmon*"):
        try:
            if (sensor / "name").read_text().strip() in {"coretemp", "k10temp", "zenpower"}:
                return round(int((sensor / "temp1_input").read_text()) / 1000)
        except (OSError, ValueError):
            continue


def gpu_utilization():
    readings = []
    nvidia = False
    for device in Path("/sys/class/drm").glob("card[0-9]*/device"):
        try:
            nvidia |= (device / "vendor").read_text().strip() == "0x10de"
            readings.append(int((device / "gpu_busy_percent").read_text()))
        except (OSError, ValueError):
            continue
    if nvidia and (cli := shutil.which("nvidia-smi")):
        try:
            result = subprocess.run(
                [cli, "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"],
                capture_output=True, text=True, check=True, timeout=1.5,
            )
            readings.extend(int(line) for line in result.stdout.splitlines() if line.strip().isdigit())
        except (OSError, subprocess.SubprocessError):
            pass
    return max((value for value in readings if 0 <= value <= 100), default=None)


def main():
    cpu = [int(value) for value in Path("/proc/stat").read_text().splitlines()[0].split()[1:9]]
    disk = shutil.disk_usage(Path.home())
    sample = {"cpu": [sum(cpu), cpu[3] + cpu[4]], "disk": [disk.used, disk.total],
              "temperature": temperature()}
    if "--gpu" in sys.argv[1:]:
        sample["gpu"] = gpu_utilization()
    print(json.dumps(sample))
    print(Path("/proc/loadavg").read_text(), end="")
    print(Path("/proc/meminfo").read_text(), end="")


if __name__ == "__main__":
    main()
