#!/bin/bash
set -euo pipefail
if [ -n "${SIGNING_KEYCHAIN:-}" ]; then security delete-keychain "$SIGNING_KEYCHAIN" || true; fi
if [ -n "${SIGNING_PROFILE_PATH:-}" ]; then rm -f -- "$SIGNING_PROFILE_PATH"; fi
for name in certificate.p12 profile.mobileprovision profile.plist profile-metadata.json ExportOptions.plist; do
  rm -f -- "$RUNNER_TEMP/$name"
done
