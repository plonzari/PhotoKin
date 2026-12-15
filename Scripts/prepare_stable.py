import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

from build_metadata import read_identity, sha256


def gh(*arguments, cwd=None):
    return subprocess.check_output(["gh", *arguments], cwd=cwd, text=True).strip()


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def main():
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
        and run["event"] in {"push", "workflow_dispatch"}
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
        gh("run", "download", run_id, "--name", name, cwd=directory)
        ipa = directory / "PhotoKin-unsigned.ipa"
        checksum = (directory / "PhotoKin-unsigned.ipa.sha256").read_text(encoding="ascii").split()
        require(checksum == [tested_sha, ipa.name] and sha256(ipa) == tested_sha, "IPA checksum mismatch")
        version, packaged_build = read_identity(ipa)
        require(packaged_build == build, "Artifact and IPA build numbers differ")

        stable_ipa = ipa.rename(directory / "PhotoKin.ipa")
        (directory / "PhotoKin.ipa.sha256").write_text(f"{tested_sha}  {stable_ipa.name}\n", encoding="ascii")
        tag = f"v{version}-build.{build}"
        existing_releases = gh("api", "--paginate", f"{api}/releases?per_page=100", "--jq", ".[].tag_name")
        require(tag not in existing_releases.splitlines(), f"Release {tag} already exists. Review it in Releases.")
        matching_refs = json.loads(gh("api", f"{api}/git/matching-refs/tags/{tag}"))
        ref = f"refs/tags/{tag}"
        existing = next((entry["object"] for entry in matching_refs if entry["ref"] == ref), None)
        if existing:
            require(existing["type"] == "commit" and existing["sha"] == commit, f"Tag {tag} points elsewhere")
        else:
            gh("api", "--method", "POST", f"{api}/git/refs", "-f", f"ref={ref}", "-f", f"sha={commit}")

        run_url = f"https://github.com/{repo}/actions/runs/{run_id}/attempts/{attempt}"
        notes = directory / "notes.md"
        notes.write_text(
            f"{os.environ['RELEASE_CHANGES'].strip()}\n\n"
            f"- Version `{version}` · build `{build}` · commit `{commit}`\n"
            f"- Passed simulator tests, unsigned iPhone Release build and IPA validation in [CI]({run_url}).\n"
            "- The owner confirmed this IPA after testing it on a physical iPhone. Sign it locally before installing.\n"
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
