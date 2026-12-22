#!/usr/bin/env bash
# Validate TestFlight configuration without printing secret values.
set -euo pipefail

missing=()

require_name() {
  local name="$1"
  local value="${!name-}"
  if [[ -z "$value" ]]; then
    missing+=("$name")
  fi
}

require_name APP_STORE_CONNECT_KEY_ID
require_name APP_STORE_CONNECT_ISSUER_ID
require_name APP_STORE_CONNECT_API_KEY
require_name APPLE_TEAM_ID
require_name IOS_BUNDLE_ID

if ((${#missing[@]} > 0)); then
  echo "TestFlight upload cannot start because required configuration is missing:"
  for name in "${missing[@]}"; do
    echo "  - $name"
  done
  echo
  echo "Add the App Store Connect API key secrets in the GitHub repository settings."
  echo "Set APPLE_TEAM_ID and optionally IOS_BUNDLE_ID as repository variables, workflow inputs, or secrets."
  echo "Secret values are never printed by this script."
  exit 1
fi

if [[ ! "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
  echo "APPLE_TEAM_ID must be the 10-character Apple Developer Team ID."
  exit 1
fi

if [[ ! "$IOS_BUNDLE_ID" =~ ^[A-Za-z0-9.-]+$ ]]; then
  echo "IOS_BUNDLE_ID contains characters that are not valid in a bundle identifier."
  exit 1
fi

echo "TestFlight configuration is present for bundle ID ${IOS_BUNDLE_ID}."
echo "Secret values were not printed."
