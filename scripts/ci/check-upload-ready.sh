#!/usr/bin/env bash
# Fail early if the project is missing pieces App Store Connect / TestFlight need.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

fail() {
  echo "Upload readiness check failed: $*"
  exit 1
}

[[ -d AgentSlack.xcodeproj ]] || fail "AgentSlack.xcodeproj is missing."
[[ -f AgentSlack.xcodeproj/xcshareddata/xcschemes/AgentSlack.xcscheme ]] || fail "Shared AgentSlack scheme is missing."
[[ -f AgentSlack/Info.plist ]] || fail "AgentSlack/Info.plist is missing."
[[ -f AgentSlack.xcodeproj/project.pbxproj ]] || fail "project.pbxproj is missing."

icon="AgentSlack/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
[[ -f "$icon" ]] || fail "App icon PNG is missing at $icon."

python3 - "$icon" <<'PY'
import struct, sys
path = sys.argv[1]
data = open(path, "rb").read()
if data[:8] != b"\x89PNG\r\n\x1a\n":
    raise SystemExit("App icon is not a PNG file.")
width, height, bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
if (width, height) != (1024, 1024):
    raise SystemExit(f"App icon must be 1024x1024, found {width}x{height}.")
if color_type in (4, 6):
    raise SystemExit("App icon PNG contains an alpha channel. App Store Connect rejects icons with transparency.")
print(f"App icon OK: {width}x{height}, color type {color_type}, bit depth {bit_depth}")
PY

python3 - <<'PY'
import plistlib, pathlib, re
plist = plistlib.loads(pathlib.Path("AgentSlack/Info.plist").read_bytes())
if "ITSAppUsesNonExemptEncryption" not in plist:
    raise SystemExit("Info.plist should declare ITSAppUsesNonExemptEncryption for TestFlight export compliance.")
print("Info.plist export-compliance key is present.")

pbx = pathlib.Path("AgentSlack.xcodeproj/project.pbxproj").read_text()
bundle_ids = set(re.findall(r"PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);", pbx))
marketing = set(re.findall(r"MARKETING_VERSION = ([^;]+);", pbx))
builds = set(re.findall(r"CURRENT_PROJECT_VERSION = ([^;]+);", pbx))
if "com.agentslack.app" not in bundle_ids and not bundle_ids:
    raise SystemExit("PRODUCT_BUNDLE_IDENTIFIER is missing from the Xcode project.")
if not marketing:
    raise SystemExit("MARKETING_VERSION is missing from the Xcode project.")
if not builds:
    raise SystemExit("CURRENT_PROJECT_VERSION is missing from the Xcode project.")
print("Bundle IDs in project:", ", ".join(sorted(bundle_ids)))
print("Marketing versions in project:", ", ".join(sorted(marketing)))
print("Project build numbers:", ", ".join(sorted(builds)))
print("The TestFlight workflow overrides CURRENT_PROJECT_VERSION with the GitHub run number so each upload increments.")
PY

echo "Upload readiness check passed."
