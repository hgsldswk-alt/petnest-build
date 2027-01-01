"""Select an available iOS simulator from simctl's JSON on stdin."""
import argparse
import json
import re
import sys


def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--promax", action="store_true")
    group.add_argument("--ipad", action="store_true")
    args = parser.parse_args()
    choices = []
    for runtime, devices in json.load(sys.stdin)["devices"].items():
        version = re.search(r"\biOS-(\d+(?:-\d+)*)$", runtime)
        if not version:
            continue
        os_version = tuple(map(int, version[1].split("-")))
        if os_version[0] < 17:
            continue
        for device in devices:
            name = device["name"]
            if not device.get("isAvailable") or not name.startswith("iPad" if args.ipad else "iPhone"):
                continue
            if args.promax and "Pro Max" not in name:
                continue
            large = "13-inch" in name if args.ipad else "Pro Max" in name
            choices.append((os_version, large, "Pro" in name, name, device["udid"]))
    if not choices:
        raise SystemExit("No matching iOS 17+ simulator")
    print(max(choices)[-1])


if __name__ == "__main__":
    main()
