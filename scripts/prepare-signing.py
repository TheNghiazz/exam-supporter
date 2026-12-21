"""Validate decoded provisioning metadata and produce Xcode export settings."""
import fnmatch
import json
import os
import pathlib
import plistlib
import re
from datetime import datetime, timezone

def metadata(profile, requested_bundle=None):
    expiry = profile["ExpirationDate"]
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    if expiry.replace(tzinfo=None) <= now:
        raise ValueError("Provisioning profile has expired")
    team = profile["TeamIdentifier"][0]
    identifier = profile["Entitlements"]["application-identifier"].split(".", 1)[1]
    bundle = requested_bundle or identifier
    if "*" in bundle or not fnmatch.fnmatchcase(bundle, identifier):
        raise ValueError("Set BUNDLE_ID to an app ID allowed by the profile")
    if not re.fullmatch(r"[A-Za-z0-9.-]+", bundle):
        raise ValueError("Invalid bundle identifier")
    if profile["Entitlements"].get("get-task-allow"):
        method = "debugging"
    elif profile.get("ProvisionsAllDevices"):
        method = "enterprise"
    elif profile.get("ProvisionedDevices"):
        method = "release-testing"
    else:
        method = "app-store-connect"
    return {"bundle_id": bundle, "team": team, "uuid": profile["UUID"], "name": profile["Name"], "method": method}

def main():
    root = pathlib.Path(os.environ["RUNNER_TEMP"])
    with (root / "profile.plist").open("rb") as stream:
        profile = plistlib.load(stream)
    data = metadata(profile, os.environ.get("BUNDLE_ID") or None)
    identity = os.environ["SIGNING_IDENTITY"]
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as stream:
        for key in ("bundle_id", "team", "uuid", "method"):
            stream.write(f"SIGN_{key.upper()}={data[key]}\n")
    options = {"method": data["method"], "teamID": data["team"], "signingStyle": "manual", "signingCertificate": identity,
               "provisioningProfiles": {data["bundle_id"]: data["uuid"]}, "manageAppVersionAndBuildNumber": False}
    with (root / "ExportOptions.plist").open("wb") as stream:
        plistlib.dump(options, stream)
    with (root / "profile-metadata.json").open("w") as stream:
        json.dump(data, stream)
    print("Profile validated. Export method is", data["method"])

if __name__ == "__main__":
    main()
