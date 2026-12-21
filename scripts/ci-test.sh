#!/bin/bash
set -euo pipefail
python3 -m unittest discover -s PythonTests -v
swift test
xcodegen generate
DEVICE_ID=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; d=json.load(sys.stdin); print(next(x["udid"] for r,v in d["devices"].items() if "iOS" in r for x in v if x["name"].startswith("iPhone")))')
xcodebuild -project HeadphoneAI.xcodeproj -scheme HeadphoneAI \
  -destination "platform=iOS Simulator,id=$DEVICE_ID" \
  -derivedDataPath build/DerivedData -resultBundlePath build/Tests.xcresult \
  CODE_SIGNING_ALLOWED=NO test
