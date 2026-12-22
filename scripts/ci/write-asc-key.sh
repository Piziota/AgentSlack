#!/usr/bin/env bash
# Write the App Store Connect API key to disk without printing it.
set -euo pipefail

if [[ -z "${APP_STORE_CONNECT_API_KEY:-}" || -z "${APP_STORE_CONNECT_KEY_ID:-}" ]]; then
  echo "APP_STORE_CONNECT_API_KEY and APP_STORE_CONNECT_KEY_ID must be set."
  exit 1
fi

# Do not echo or mask-print the key. GitHub redacts registered secrets, and
# writing the PEM to the log would expose it before masking.

key_dir="${RUNNER_TEMP:-/tmp}/asc-private-keys"
mkdir -p "$key_dir"
chmod 700 "$key_dir"
key_path="$key_dir/AuthKey_${APP_STORE_CONNECT_KEY_ID}.p8"

umask 077
if printf '%s' "$APP_STORE_CONNECT_API_KEY" | grep -q "BEGIN"; then
  printf '%s\n' "$APP_STORE_CONNECT_API_KEY" > "$key_path"
else
  if ! printf '%s' "$APP_STORE_CONNECT_API_KEY" | base64 --decode > "$key_path"; then
    echo "APP_STORE_CONNECT_API_KEY is neither a PEM key nor valid base64."
    rm -f "$key_path"
    exit 1
  fi
fi

if ! grep -q "BEGIN" "$key_path"; then
  echo "The decoded App Store Connect API key does not look like a PEM private key."
  rm -f "$key_path"
  exit 1
fi

# altool looks for AuthKey_<KEYID>.p8 in the standard private_keys locations.
mkdir -p "$HOME/.appstoreconnect/private_keys"
chmod 700 "$HOME/.appstoreconnect/private_keys"
cp "$key_path" "$HOME/.appstoreconnect/private_keys/AuthKey_${APP_STORE_CONNECT_KEY_ID}.p8"
chmod 600 "$key_path" "$HOME/.appstoreconnect/private_keys/AuthKey_${APP_STORE_CONNECT_KEY_ID}.p8"

if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "ASC_KEY_PATH=$key_path" >> "$GITHUB_ENV"
fi

echo "App Store Connect API key was written to a private temporary file."
