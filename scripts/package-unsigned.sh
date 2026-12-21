#!/bin/bash
set -euo pipefail
xcodebuild -project HeadphoneAI.xcodeproj -scheme HeadphoneAI -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/HeadphoneAI.xcarchive \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO archive
mkdir -p build/unsigned/Payload
cp -R build/HeadphoneAI.xcarchive/Products/Applications/HeadphoneAI.app build/unsigned/Payload/
(cd build/unsigned && /usr/bin/zip -qry ../HeadphoneAI-unsigned.ipa Payload)
python3 - <<'PY'
import zipfile
with zipfile.ZipFile('build/HeadphoneAI-unsigned.ipa') as z:
    assert 'Payload/HeadphoneAI.app/Info.plist' in z.namelist()
    assert 'Payload/HeadphoneAI.app/HeadphoneAI' in z.namelist()
print('Unsigned IPA structure validated. Requires signing before installation.')
PY
python3 scripts/validate-ipa.py build/HeadphoneAI-unsigned.ipa
