import json
import re
import sys


def select_simulator(inventory):
    candidates = []
    for runtime, devices in inventory["devices"].items():
        match = re.fullmatch(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(27(?:-\d+){1,2})", runtime)
        if not match:
            continue
        version = tuple(int(part) for part in match[1].split("-"))
        for device in devices:
            if device["isAvailable"] and device["name"].startswith("iPhone "):
                candidates.append((version, device["name"], device["udid"]))

    if not candidates:
        raise ValueError("No available iPhone simulator on an iOS 27 runtime.")

    return max(candidates, key=lambda entry: (entry[1] == "iPhone 18 Pro", *entry))


if __name__ == "__main__":
    try:
        version, name, udid = select_simulator(json.load(sys.stdin))
    except ValueError as error:
        sys.exit(str(error))

    print(f"Using {name}, iOS {'.'.join(map(str, version))} ({udid})", file=sys.stderr)
    print(udid)
