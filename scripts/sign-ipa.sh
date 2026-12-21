#!/bin/bash
set -euo pipefail
xcodebuild -project HeadphoneAI.xcodeproj -scheme HeadphoneAI -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/HeadphoneAI-signed.xcarchive \
  PRODUCT_BUNDLE_IDENTIFIER="$SIGN_BUNDLE_ID" DEVELOPMENT_TEAM="$SIGN_TEAM" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$SIGNING_IDENTITY" \
  PROVISIONING_PROFILE_SPECIFIER="$SIGN_UUID" \
  OTHER_CODE_SIGN_FLAGS="--keychain $SIGNING_KEYCHAIN" archive
xcodebuild -exportArchive -archivePath build/HeadphoneAI-signed.xcarchive \
  -exportOptionsPlist "$RUNNER_TEMP/ExportOptions.plist" -exportPath build/signed
test -n "$(find build/signed -name '*.ipa' -print -quit)"
codesign --verify --deep --strict build/HeadphoneAI-signed.xcarchive/Products/Applications/HeadphoneAI.app
