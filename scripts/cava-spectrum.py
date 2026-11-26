#!/usr/bin/env python3
import configparser
import os

from lunara_paths import CONFIG_HOME, SOURCE


def configured_framerate(default: int) -> int:
    config = configparser.ConfigParser(interpolation=None, inline_comment_prefixes=(";", "#"), strict=False)
    try:
        config.read(CONFIG_HOME / "cava" / "config", encoding="utf-8")
        rate = config.getint("general", "framerate", fallback=default)
        return rate if rate > 0 else default
    except (OSError, ValueError, configparser.Error):
        return default


def main() -> None:
    template = configparser.ConfigParser(interpolation=None)
    template.read(SOURCE / "vendor" / "serpantinum" / "cava.conf", encoding="utf-8")
    template.set("general", "framerate", str(configured_framerate(template.getint("general", "framerate"))))
    fd = os.memfd_create("lunara-cava")
    with os.fdopen(os.dup(fd), "w", encoding="utf-8") as config:
        template.write(config)
    os.lseek(fd, 0, os.SEEK_SET)
    os.set_inheritable(fd, True)
    os.execvp("cava", ["cava", "-p", f"/proc/self/fd/{fd}"])


if __name__ == "__main__":
    main()
