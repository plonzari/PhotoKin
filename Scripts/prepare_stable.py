import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

from build_metadata import sha256
from verify_artifact import require, verify


def gh(*arguments, cwd=None):
    return subprocess.check_output(["gh", *arguments], cwd=cwd, text=True).strip()


def main():
    require(os.environ.get("IPHONE_CONFIRMED") == "true", "Owner confirmation required")
    require(os.environ["RELEASE_CHANGES"].strip() and os.environ["RELEASE_LIMITATIONS"].strip(), "Missing notes")
    artifact_id = os.environ["ARTIFACT_ID"].strip()
    tested_sha = os.environ["TESTED_SHA256"].strip().lower()
    require(re.fullmatch(r"[0-9]+", artifact_id), "Expected a numeric artifact ID")
    require(re.fullmatch(r"[0-9a-f]{64}", tested_sha), "Expected the tested IPA's SHA-256")
    repo = os.environ["GH_REPO"]
    api = f"repos/{repo}"
    artifact = json.loads(gh("api", f"{api}/actions/artifacts/{artifact_id}"))
    name = artifact["name"]
    identity = re.fullmatch(r"PhotoKin-unsigned-([0-9]+)-([0-9]+)", name)
    require(identity and not artifact["expired"], "Expected an available PhotoKin iOS artifact")
    build, attempt = identity.groups()
    source = artifact["workflow_run"]
    run_id = str(source["id"])
    commit = source["head_sha"]
    run = json.loads(gh("api", f"{api}/actions/runs/{run_id}/attempts/{attempt}"))
    require(
        run["path"] == ".github/workflows/ios.yml"
        and run["event"] == "push"
        and str(artifact["id"]) == artifact_id
        and str(run["id"]) == run_id
        and run["head_repository"]["full_name"] == repo
        and run["head_branch"] == "main"
        and source["repository_id"] == source["head_repository_id"]
        and run["head_sha"] == commit
        and str(run["run_number"]) == build
        and str(run["run_attempt"]) == attempt
        and run["conclusion"] == "success",
        "Expected a successful main build matching the artifact and attempt",
    )

    with tempfile.TemporaryDirectory() as work:
        directory = Path(work)
        ipa = verify(directory, artifact_id, artifact["digest"], build, attempt, run_id, commit)
        require(sha256(ipa) == tested_sha, "Incorrect owner hash")
        experiment = f"experimental-{build}-{attempt}"
        release = json.loads(gh("api", f"{api}/releases/tags/{experiment}"))
        target = json.loads(gh("api", f"{api}/git/ref/tags/{experiment}"))
        require(target["object"]["sha"] == commit and release["prerelease"] and release["immutable"],
                "Unexpected experimental release")
        assets = {asset["name"]: asset["digest"] for asset in release["assets"]}
        for file in directory.iterdir():
            require(assets.get(file.name) == "sha256:" + sha256(file), "Archive mismatch")
        version = "1.0.0"
        stable_ipa = ipa.rename(directory / "PhotoKin.ipa")
        (directory / "PhotoKin.ipa.sha256").write_text(f"{tested_sha}  {stable_ipa.name}\n", encoding="ascii")
        require(sha256(stable_ipa) == tested_sha, "Copy mismatch")
        tag = f"v{version}"
        existing_releases = gh("api", "--paginate", f"{api}/releases?per_page=100", "--jq", ".[].tag_name")
        require(tag not in existing_releases.splitlines(), f"Release {tag} already exists. Review it in Releases.")
        matching_refs = json.loads(gh("api", f"{api}/git/matching-refs/tags/{tag}"))
        ref = f"refs/tags/{tag}"
        existing = next((entry["object"] for entry in matching_refs if entry["ref"] == ref), None)
        require(existing is None, "Existing tag requires manual review")
        gh("api", "--method", "POST", f"{api}/git/refs", "-f", f"ref={ref}", "-f", f"sha={commit}")

        run_url = f"https://github.com/{repo}/actions/runs/{run_id}/attempts/{attempt}"
        notes = directory / "notes.md"
        notes.write_text(
            f"{os.environ['RELEASE_CHANGES'].strip()}\n\n"
            f"- Version `{version}` · build `{build}` · commit `{commit}`\n"
            f"- Passed simulator tests, unsigned iPhone Release build and IPA validation in [CI]({run_url}).\n"
            "- The owner confirmed this IPA after testing it on a physical iPhone. Sign locally with the same account, team and effective identifier. Update in place.\n"
            f"- Unsigned IPA SHA-256 `{tested_sha}`\n\n"
            f"### Known limitations\n\n{os.environ['RELEASE_LIMITATIONS'].strip()}\n",
            encoding="utf-8",
        )
        url = gh(
            "release", "create", tag, "PhotoKin.ipa", "PhotoKin.ipa.sha256",
            "--draft", "--verify-tag", "--title", f"PhotoKin {version} (build {build})",
            "--notes-file", str(notes), cwd=directory,
        )
        with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a", encoding="utf-8") as summary:
            summary.write(f"[Review the PhotoKin release draft]({url})\n")


if __name__ == "__main__":
    main()
