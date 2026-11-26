from pathlib import Path
import json
import shutil


def temperature():
    for sensor in Path("/sys/class/hwmon").glob("hwmon*"):
        try:
            if (sensor / "name").read_text().strip() in {"coretemp", "k10temp", "zenpower"}:
                return round(int((sensor / "temp1_input").read_text()) / 1000)
        except (OSError, ValueError):
            continue


def main():
    cpu = [int(value) for value in Path("/proc/stat").read_text().splitlines()[0].split()[1:9]]
    disk = shutil.disk_usage(Path.home())
    print(json.dumps({"cpu": [sum(cpu), cpu[3] + cpu[4]], "disk": [disk.used, disk.total],
                      "temperature": temperature()}))
    print(Path("/proc/loadavg").read_text(), end="")
    print(Path("/proc/meminfo").read_text(), end="")


if __name__ == "__main__":
    main()
