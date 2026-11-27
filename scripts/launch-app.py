import subprocess
import sys


def main() -> int:
    directory, *command = sys.argv[1:]
    try:
        subprocess.Popen(command, cwd=directory or None, start_new_session=True,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError as error:
        name = error.filename or command[0]
        print(f"Could not open {name}: {error.strerror}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
