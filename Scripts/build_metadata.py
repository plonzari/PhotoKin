import hashlib
import json
import os
import plistlib
import re
import sys
from pathlib import Path
from zipfile import ZipFile


def read_identity(ipa):
    with ZipFile(ipa) as archive:
        info = plistlib.loads(archive.read("Payload/PhotoKin.app/Info.plist"))
    version = info["CFBundleShortVersionString"]
    build = info["CFBundleVersion"]
    if info["CFBundleIdentifier"] != "com.sorin.photokin":
        raise ValueError("Unexpected PhotoKin bundle identifier")
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version) or not re.fullmatch(r"[0-9]+", build):
        raise ValueError("Unexpected PhotoKin version or build number")
    return version, build


def sha256(ipa):
    with ipa.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


if __name__ == "__main__":
    directory = Path(sys.argv[1])
    ipa = directory / "PhotoKin-unsigned.ipa"
    version, build = read_identity(ipa)
    if version != "1.0.0" or int(build) <= 22 or build != os.environ["GITHUB_RUN_NUMBER"]:
        sys.exit("Unexpected release version or build number")
    metadata = {
        "version": version,
        "build": build,
        "commit": os.environ["GITHUB_SHA"],
        "run_id": os.environ["GITHUB_RUN_ID"],
        "attempt": os.environ["GITHUB_RUN_ATTEMPT"],
        "sha256": sha256(ipa),
    }
    (directory / "build.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(f"PhotoKin `{version}` · build `{build}` · revision `{metadata['commit']}`")
    print(f"\nUnsigned IPA SHA-256 `{metadata['sha256']}`")
