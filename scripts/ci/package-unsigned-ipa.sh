#!/usr/bin/env bash
# Package a built .app into a standard unsigned IPA: Payload/AgentSlack.app
set -euo pipefail

app_path="${1:-}"
ipa_path="${2:-}"

if [[ -z "$app_path" || -z "$ipa_path" ]]; then
  echo "Usage: $0 /path/to/AgentSlack.app /path/to/AgentSlack.ipa"
  exit 1
fi

if [[ ! -d "$app_path" ]]; then
  echo "App bundle not found: $app_path"
  exit 1
fi

if [[ ! -f "$app_path/Info.plist" && ! -f "$app_path/AgentSlack" ]]; then
  echo "The app bundle looks incomplete: $app_path"
  exit 1
fi

work_dir="$(mktemp -d)"
cleanup() { rm -rf "$work_dir"; }
trap cleanup EXIT

mkdir -p "$work_dir/Payload"
cp -R "$app_path" "$work_dir/Payload/AgentSlack.app"

# IPA files are zip archives. Store the Payload directory at the archive root.
(
  cd "$work_dir"
  rm -f "$ipa_path"
  zip -qry "$ipa_path" Payload
)

if ! unzip -l "$ipa_path" | grep -q "Payload/AgentSlack.app/"; then
  echo "IPA packaging failed: Payload/AgentSlack.app is missing."
  exit 1
fi

echo "Wrote unsigned IPA: $ipa_path"
unzip -l "$ipa_path" | sed -n '1,20p'
