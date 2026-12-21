#!/bin/bash
set -euo pipefail
test -n "${BUILD_CERTIFICATE_BASE64:-}" || { echo 'Missing BUILD_CERTIFICATE_BASE64 secret'; exit 1; }
test -n "${BUILD_PROVISION_PROFILE_BASE64:-}" || { echo 'Missing BUILD_PROVISION_PROFILE_BASE64 secret'; exit 1; }
umask 077
printf '%s' "$BUILD_CERTIFICATE_BASE64" | base64 --decode > "$RUNNER_TEMP/certificate.p12"
printf '%s' "$BUILD_PROVISION_PROFILE_BASE64" | base64 --decode > "$RUNNER_TEMP/profile.mobileprovision"
KEYCHAIN_PASSWORD=$(openssl rand -hex 24)
echo "::add-mask::$KEYCHAIN_PASSWORD"
KEYCHAIN_PATH="$RUNNER_TEMP/headphone-signing.keychain-db"
echo "SIGNING_KEYCHAIN=$KEYCHAIN_PATH" >> "$GITHUB_ENV"
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
security set-keychain-settings -lut 7200 "$KEYCHAIN_PATH"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH"
security import "$RUNNER_TEMP/certificate.p12" -P "${P12_PASSWORD:-}" -t cert -f pkcs12 -k "$KEYCHAIN_PATH" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN_PATH" >/dev/null
security list-keychains -d user -s "$KEYCHAIN_PATH" "$HOME/Library/Keychains/login.keychain-db"
SIGNING_IDENTITY=$(security find-identity -v -p codesigning "$KEYCHAIN_PATH" | sed -n 's/.*) \([A-F0-9]\{40\}\) .*/\1/p' | head -n 1)
test -n "$SIGNING_IDENTITY" || { echo 'No valid signing identity in P12'; exit 1; }
export SIGNING_IDENTITY
echo "SIGNING_IDENTITY=$SIGNING_IDENTITY" >> "$GITHUB_ENV"
security cms -D -i "$RUNNER_TEMP/profile.mobileprovision" > "$RUNNER_TEMP/profile.plist"
python3 scripts/prepare-signing.py
PROFILE_UUID=$(python3 -c 'import json,os; print(json.load(open(os.path.join(os.environ["RUNNER_TEMP"], "profile-metadata.json")))["uuid"])')
PROFILE_DIR="$HOME/Library/MobileDevice/Provisioning Profiles"
mkdir -p "$PROFILE_DIR"
cp "$RUNNER_TEMP/profile.mobileprovision" "$PROFILE_DIR/$PROFILE_UUID.mobileprovision"
echo "SIGNING_PROFILE_PATH=$PROFILE_DIR/$PROFILE_UUID.mobileprovision" >> "$GITHUB_ENV"
