import hashlib
import io
import json
import os
import plistlib
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

import prepare_stable


def digest(data):
    return hashlib.sha256(data).hexdigest()


class PromotionTests(unittest.TestCase):
    def exercise(self, change="", success=False):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            commit = "a" * 40
            ipa = io.BytesIO()
            with ZipFile(ipa, "w") as archive:
                archive.writestr("Payload/PhotoKin.app/Info.plist", plistlib.dumps({
                    "CFBundleShortVersionString": "0.2.2" if change == "plist" else "1.0.0",
                    "CFBundleIdentifier": "com.sorin.photokin", "CFBundleVersion": "23",
                }))
            data = ipa.getvalue()
            sha = digest(data)
            manifest = dict(version="1.0.0", build="23", attempt="1", run_id="9", commit=commit, sha256=sha)
            if change == "manifest":
                manifest["run_id"] = "8"
            name = "PhotoKin-unsigned.ipa"
            files = {name: data, name + ".sha256": (sha + "  " + (name if change != "filename" else "x")).encode(),
                     "build.json": json.dumps(manifest).encode()}
            if change == "extra":
                files["../extra"] = b""
            outer = io.BytesIO()
            with ZipFile(outer, "w") as archive:
                for key, value in files.items():
                    archive.writestr(key, value)
            repo = "example/app"
            artifact = dict(id=1, name="PhotoKin-unsigned-23-1", expired=change == "expired",
                            digest=digest(outer.getvalue()) if change != "zip" else "0" * 64,
                            workflow_run=dict(id=9, head_sha=commit, repository_id=1, head_repository_id=1))
            run = dict(id=9, path=".github/workflows/ios.yml", event="push", head_branch="main",
                       head_repository=dict(full_name=repo), head_sha=commit, run_number=23,
                       run_attempt=1, conclusion="success")
            if change in run:
                run[change] = dict(full_name="fork") if change == "head_repository" else "wrong"
            release = dict(prerelease=True, immutable=True,
                           assets=[dict(name=k, digest="sha256:" + digest(v)) for k, v in files.items()])
            writes = []

            def gh(*args, cwd=None):
                if args[:2] == ("release", "create"):
                    writes.append(args)
                    self.assertIn("--draft", args)
                    self.assertEqual(args[2], "v1.0.0")
                    self.assertEqual((cwd / "PhotoKin.ipa").read_bytes(), data)
                    self.assertEqual((cwd / "PhotoKin.ipa.sha256").read_text().split(), [sha, "PhotoKin.ipa"])
                    return "draft"
                if "--method" in args:
                    writes.append(args)
                    self.assertIn("sha=" + commit, args)
                    self.assertIn("ref=refs/tags/v1.0.0", args)
                    return ""
                if "--paginate" in args:
                    return "v1.0.0" if change == "existing" else ""
                for key, result in [("artifacts/", artifact), ("runs/", run), ("releases/tags", release),
                                    ("git/ref/", {"object": {"sha": "x" if change == "tag" else commit}}),
                                    ("matching-refs", [])]:
                    if key in args[1]:
                        return json.dumps(result)
                self.fail(args)

            def download(args, stdout, check):
                self.assertTrue(args[-1].endswith("/artifacts/1/zip"))
                stdout.write(outer.getvalue())

            env = dict(GH_REPO=repo, IPHONE_CONFIRMED="false" if change == "owner" else "true",
                       RELEASE_CHANGES="Changes", RELEASE_LIMITATIONS="Limits",
                       ARTIFACT_ID="abc" if change == "id" else "1", GITHUB_RUN_ATTEMPT="2",
                       TESTED_SHA256="0" * 64 if change == "hash" else sha,
                       GITHUB_STEP_SUMMARY=str(folder / "summary"))
            with patch.dict(os.environ, env), patch.object(prepare_stable, "gh", gh), patch(
                "verify_artifact.subprocess.run", download
            ):
                if success:
                    prepare_stable.main()
                    self.assertEqual(len(writes), 2)
                else:
                    with self.assertRaises(SystemExit):
                        prepare_stable.main()
                    self.assertFalse(writes)

    def test_exact_bytes_from_original_attempt(self):
        self.exercise(success=True)

    def test_rejection_before_writes(self):
        for change in ("id", "owner", "expired", "hash", "event", "head_branch", "head_repository",
                       "head_sha", "run_attempt", "run_number", "conclusion", "zip", "extra", "plist",
                       "manifest", "filename", "tag", "existing"):
            with self.subTest(change=change):
                self.exercise(change)
