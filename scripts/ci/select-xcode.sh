#!/usr/bin/env bash
# Select a GitHub-hosted Xcode install. App Store Connect uploads need Xcode 26+.
set -euo pipefail

require_xcode_26="${REQUIRE_XCODE_26:-0}"

candidates=(
  "/Applications/Xcode_26.6.app"
  "/Applications/Xcode_26.5.app"
  "/Applications/Xcode_26.4.app"
  "/Applications/Xcode_26.3.app"
  "/Applications/Xcode.app"
)

selected=""
for app in "${candidates[@]}"; do
  if [[ -d "$app" ]]; then
    selected="$app"
    break
  fi
done

if [[ -z "$selected" ]]; then
  echo "No Xcode installation was found under /Applications."
  exit 1
fi

sudo xcode-select -s "$selected/Contents/Developer"
echo "Selected Xcode at $selected"
xcodebuild -version
xcodebuild -showsdks | sed -n '1,20p'

version_line="$(xcodebuild -version | awk '/^Xcode / { print $2 }')"
major="${version_line%%.*}"
if [[ "$require_xcode_26" == "1" && "$major" -lt 26 ]]; then
  echo "This workflow requires Xcode 26 or later because App Store Connect rejects uploads built with older SDKs."
  echo "Selected version: ${version_line:-unknown}"
  exit 1
fi
