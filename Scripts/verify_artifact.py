"""Verify the original Actions upload before archiving or promotion."""

import hashlib
import json
import os
import stat
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZipFile

from build_metadata import read_identity, sha256


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def verify(directory, artifact_id, digest, build, attempt, run_id, commit):
    name = "PhotoKin-unsigned.ipa"
    expected = {name, name + ".sha256", "build.json"}
    require(artifact_id.isdecimal() and int(build) > 22, "Invalid candidate identity")
    with tempfile.TemporaryFile() as output:
        endpoint = f"repos/{os.environ['GH_REPO']}/actions/artifacts/{artifact_id}/zip"
        subprocess.run(["gh", "api", endpoint], stdout=output, check=True)
        output.seek(0)
        actual = hashlib.file_digest(output, "sha256").hexdigest()
        require(actual == digest.removeprefix("sha256:"), "Wrong ZIP digest")
        with ZipFile(output) as archive:
            require(len(archive.infolist()) == 3 and set(archive.namelist()) == expected, "Wrong ZIP entries")
            for item in archive.infolist():
                require(stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG), "Not a regular file")
                require(item.file_size <= 256 * 1024 * 1024, "Oversized entry")
            archive.extractall(directory)
    ipa = directory / name
    checksum = sha256(ipa)
    require((directory / (name + ".sha256")).read_text("ascii").split() == [checksum, name], "Wrong checksum")
    require(read_identity(ipa) == ("1.0.0", build), "Wrong packaged identity")
    require(json.loads((directory / "build.json").read_text("utf8")) == {
        "version": "1.0.0", "build": build, "attempt": attempt, "run_id": run_id,
        "commit": commit, "sha256": checksum,
    }, "Wrong build manifest")
    return ipa


if __name__ == "__main__":
    env = os.environ
    number = env["GITHUB_RUN_NUMBER"]
    attempt = env["PRODUCER"]
    require(env["UPLOAD_NAME"] == f"PhotoKin-unsigned-{number}-{attempt}", "Wrong artifact name")
    verify(Path.cwd(), env["UPLOAD_ID"], env["UPLOAD_DIGEST"], number, attempt,
           env["GITHUB_RUN_ID"], env["GITHUB_SHA"])
