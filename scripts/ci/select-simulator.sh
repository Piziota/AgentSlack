#!/usr/bin/env bash
# Print an xcodebuild destination for an available iPhone simulator.
set -euo pipefail

destination="$(
  python3 - <<'PY'
import json, subprocess, sys

raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
data = json.loads(raw)
preferred_names = [
    "iPhone 17",
    "iPhone 17 Pro",
    "iPhone 16",
    "iPhone 16e",
]
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime and "iphoneos" not in runtime.lower() and "SimRuntime.iOS" not in runtime:
        # simctl runtime keys look like com.apple.CoreSimulator.SimRuntime.iOS-26-5
        if "iOS-" not in runtime and ".iOS-" not in runtime:
            continue
    os_version = runtime.split("iOS-")[-1].replace("-", ".") if "iOS-" in runtime else ""
    for device in devices:
        if not device.get("isAvailable", True):
            continue
        name = device.get("name", "")
        if not name.startswith("iPhone"):
            continue
        candidates.append((os_version, name, device.get("udid", "")))

if not candidates:
    sys.stderr.write("No available iPhone simulator was found on this runner.\n")
    sys.exit(1)

def score(item):
    os_version, name, _udid = item
    try:
        os_tuple = tuple(int(part) for part in os_version.split(".") if part.isdigit())
    except ValueError:
        os_tuple = (0,)
    name_rank = preferred_names.index(name) if name in preferred_names else len(preferred_names)
    return (os_tuple, -name_rank)

candidates.sort(key=score, reverse=True)
os_version, name, udid = candidates[0]
if udid:
    print(f"platform=iOS Simulator,id={udid}")
else:
    print(f"platform=iOS Simulator,name={name},OS={os_version}")
print(f"Using simulator {name} iOS {os_version}", file=sys.stderr)
PY
)"

echo "$destination"
