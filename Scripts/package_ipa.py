import hashlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile


def check(condition, message):
    if not condition:
        raise ValueError(message)


def validate_app(app, build_number):
    expected_files = {"Info.plist", "PhotoKin", "Assets.car", "PkgInfo"}
    files = sorted(app.iterdir())
    compiled_icon_present = False
    for path in files:
        # The compiled catalog can include both icon idioms. The plist defines the supported device family.
        known_icon = re.fullmatch(r"AppIcon\d+x\d+(?:@[23]x)?(?:~(?:iphone|ipad))?\.png", path.name)
        check(
            not path.is_symlink() and path.is_file() and (path.name in expected_files or known_icon),
            f"Unexpected app bundle entry: {path.name}",
        )
        if known_icon or path.name == "Assets.car":
            compiled_icon_present = True
    check(compiled_icon_present, "Missing compiled app icon resources.")

    with (app / "Info.plist").open("rb") as stream:
        info = plistlib.load(stream)
    expected_info = {
        "CFBundleIdentifier": "com.sorin.photokin",
        "CFBundleExecutable": "PhotoKin",
        "CFBundlePackageType": "APPL",
        "MinimumOSVersion": "27.0",
        "CFBundleSupportedPlatforms": ["iPhoneOS"],
        "UIDeviceFamily": [1],
        "CFBundleVersion": build_number,
    }
    for key, expected in expected_info.items():
        check(info.get(key) == expected, f"{key} must be {expected!r}, got {info.get(key)!r}")
    check(bool(info.get("CFBundleShortVersionString")), "Missing app version.")
    icon = info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {})
    check(icon.get("CFBundleIconName") == "AppIcon", "Missing primary app icon in Info.plist.")
    check(
        not any(key.startswith("NSPhotoLibrary") for key in info),
        "M1 must ship without a Photos usage description.",
    )

    executable = app / info["CFBundleExecutable"]
    check(executable.is_file() and executable.stat().st_mode & 0o111, "Missing app executable bit.")
    architectures = subprocess.check_output(["xcrun", "lipo", "-archs", executable], text=True)
    check(architectures.strip() == "arm64", f"Unexpected architectures: {architectures.strip()}")
    build = subprocess.check_output(
        ["xcrun", "vtool", "-arch", "arm64", "-show-build", executable], text=True
    )
    check(re.search(r"^\s*platform IOS\s*$", build, re.MULTILINE), "Expected an iOS device Mach-O.")
    check(re.search(r"^\s*minos 27\.0(?:\.0)?\s*$", build, re.MULTILINE), "Expected iOS 27.0 minimum.")

    signing = subprocess.run(["codesign", "-d", "--verbose=2", executable], capture_output=True, text=True)
    check(
        signing.returncode != 0 and "code object is not signed at all" in signing.stderr,
        f"Expected unsigned executable. codesign reported: {signing.stderr.strip()}",
    )
    print(
        f"Verified {info['CFBundleIdentifier']} {info['CFBundleShortVersionString']} "
        f"({info['CFBundleVersion']}), unsigned arm64 iPhoneOS."
    )
    print("IPA app contents:", ", ".join(path.name for path in files))


def package(app, output, build_number):
    check(app.name == "PhotoKin.app" and app.is_dir(), "Expected the Release-iphoneos PhotoKin.app.")
    output.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as work:
        staging = Path(work)
        expected = Path("Payload/PhotoKin.app")
        payload = staging / expected.parent
        payload.mkdir()
        shutil.copytree(app, staging / expected, symlinks=True)
        ipa = staging / "PhotoKin-unsigned.ipa"
        subprocess.run(["ditto", "-c", "-k", "--norsrc", "--keepParent", payload, ipa], check=True)
        with ZipFile(ipa) as archive:
            names = archive.namelist()
            check(len(set(names)) == len(names), "Duplicate IPA entries.")
            directories = {"Payload/", expected.as_posix() + "/"}
            for name in names:
                parent, _, filename = name.rpartition("/")
                check(
                    name in directories or (parent == expected.as_posix() and filename not in {"", ".", ".."}),
                    f"Unexpected IPA entry: {name}",
                )
            check(archive.testzip() is None, "IPA CRC check failed.")

        extracted = staging / "extracted"
        subprocess.run(["ditto", "-x", "-k", ipa, extracted], check=True)
        validate_app(extracted / expected, build_number)
        shutil.copyfile(ipa, output / ipa.name)
        digest = hashlib.sha256(ipa.read_bytes()).hexdigest()
        (output / (ipa.name + ".sha256")).write_text(f"{digest}  {ipa.name}\n", encoding="ascii")
        print(f"SHA-256 {digest}")


if __name__ == "__main__":
    try:
        package(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3])
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(f"IPA validation failed: {error}")
