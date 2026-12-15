# PhotoKin

PhotoKin is a planned native iPhone app for finding similar photos, comparing them and manually removing unwanted copies. It will analyze photos on the device. The main screen and About will both say **Inspired by Nicu**.

**Try visual search.** In **Clean**, tap **Browse Photos**, allow full or selected photo access, and tap a photo in **Explore**. PhotoKin compares it on the iPhone with up to 200 accessible photos nearby in capture-date order. Move the **Similarity** slider to filter the results. **Settings → Download from iCloud** is optional and starts off. Photos saved from Google Photos into Apple Photos can enter the same library. The app reads your library and leaves editing and deletion for later. See [Progress](PROGRESS.md) for the current IPA and iPhone evidence.

| Start here | Use it for |
| --- | --- |
| [Progress](PROGRESS.md) | Current state, evidence, blockers and next task |
| [Roadmap](ROADMAP.md) | Milestones and acceptance tests |
| [Specification](SPECIFICATION.md) | Product, privacy and delivery requirements |
| [Architecture](ARCHITECTURE.md) | Apple API references, algorithms, storage and repository layout |
| [Installation](INSTALLATION.md) | Publish from Windows, download an IPA, sign, install and update |
| [Troubleshooting](TROUBLESHOOTING.md) | GitHub, build, signing and device problems |
| [Agent instructions](AGENTS.md) | Working agreement for future Codex sessions |

## Windows 11 setup

1. Use [the GitHub Desktop walkthrough](INSTALLATION.md#1-publish-the-existing-repository) to publish the existing repository. For a later fresh checkout, use that repository's **Code → HTTPS** URL with **File → Clone repository** in Desktop or `git clone`. In PowerShell, inspect `git status --short --branch` and `git remote -v`.
2. Keep changes on a branch for review. Review source, commit metadata and CI outputs before publishing. Keep personal photos, real metadata, app databases, device logs, signing material, Apple Account credentials and verification codes off GitHub.
3. Edit `project.yml` and Swift sources in Windows. The workflow generates the Xcode project on macOS. Project files, DerivedData, result bundles, packages and local signing files are ignored by Git.

## GitHub Actions build contract for M1

The [iOS workflow](.github/workflows/ios.yml) uses `xcode-27`, a standard arm64 runner with free standard runner usage for public repositories. As of 2026-12-15 its inventory lists Xcode 27.2 and iPhone 18 Pro simulators on iOS 27.0 and 27.2. Check the current inventory and SDK matrix before changing the pin. [GitHub runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) · [Standard runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) · [Apple SDK matrix](https://developer.apple.com/xcode/system-requirements/)

1. The workflow runs on relevant pull requests and pushes to `main`, and supports manual dispatch. It uses `contents: read` and cancels superseded branch runs. Checkout v7.0.1 and upload-artifact v7.0.2 use their full release commit SHAs. Checkout does not persist credentials. The device job uses no signing secrets. [GitHub action pinning](https://docs.github.com/en/actions/reference/security/secure-use)
2. It selects Xcode 27.2 via `DEVELOPER_DIR`, logs the runner image, Xcode build, Swift version, SDKs and simulators, then resolves an available iOS 27 iPhone by UDID. The selector prefers the 18 Pro, then the newest available runtime within that model preference.
3. It verifies the published SHA-256 for XcodeGen 2.49.1, then generates the project from [project.yml](project.yml). The shared PhotoKin scheme builds the app and runs both test targets. The deployment floor is iOS 27.0, the device family is iPhone, and the app ID is `com.sorin.photokin`. CI uses the workflow run number as the bundle build number. [XcodeGen release](https://github.com/yonaskolb/XcodeGen/releases/tag/2.49.1)
4. It builds Release for generic **device** iOS in a fresh build directory. The PhotoKin target sets its device family explicitly so the generated app targets iPhone. The workflow checks the device package before starting simulator tests. Key macOS commands are below. [Apple Xcode CLI](https://developer.apple.com/documentation/xcode/xcode-command-line-tool-reference) · [Apple build settings](https://developer.apple.com/documentation/xcode/build-settings-reference)

```bash
set -euo pipefail
xcodebuild -version
xcodebuild -showsdks
xcodegen generate --spec project.yml
xcodebuild -project PhotoKin.xcodeproj -scheme PhotoKin \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$RUNNER_TEMP/DeviceBuild" \
  CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  AD_HOC_CODE_SIGNING_ALLOWED=NO build
```

5. The [packaging script](Scripts/package_ipa.py) stages the complete app under `Payload/PhotoKin.app`, zips it with executable permissions and unpacks it for verification. It checks the bundle and build identity, deployment floor, app icon, arm64 iPhoneOS Mach-O, explicit unsigned state and expected file list. It generates a SHA-256 file for the IPA.
6. It runs the unit and UI tests against the selected simulator. Successful `main` pushes and manual `main` runs then upload the IPA and checksum for seven days. The result bundle and raw simulator diagnostics stay on the runner. Record the commit, run link, test totals and artifact name in [Progress](PROGRESS.md), then complete device acceptance separately. [Workflow artifacts](https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts)

## Get an IPA on Windows

Open **Actions → iOS → Run workflow** on `main` or select a successful `main` run. Confirm its commit and both test and device build results. Download the artifact from the run summary and extract the outer ZIP, leaving the IPA intact. In its directory run the following and compare it with `PhotoKin-unsigned.ipa.sha256`. [GitHub artifact download](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\PhotoKin-unsigned.ipa
```

If the artifact expired, rebuild the trusted revision. A checksum verifies file integrity. Review the source and build provenance before installing.

## Free Apple Account limits

[Apple's Personal Team documentation](https://developer.apple.com/help/account/basics/about-your-developer-account) describes personal testing through Xcode. [Sideloadly](https://sideloadly.io/) is a separate third-party signing tool. Verify compatibility on the actual device in M1.

| Limit | Consequence |
| --- | --- |
| Up to 10 App IDs and 3 registered devices, with seven-day expiry | Keep one stable identifier and avoid unnecessary extensions or test identities. |
| Up to 3 installed apps per device under free provisioning | Allow a free slot for PhotoKin. |
| Provisioning profiles expire seven days after issuance | Refresh before expiry, for example on day six. An expired app may stop opening until re-signed. |
| Personal testing and limited capabilities | No App Store or TestFlight delivery on this path. Avoid paid capabilities, including CloudKit sync. iCloud Photos is managed by Photos. |

## Sign, install and update on iPhone

Follow the [Windows and iPhone checklist](INSTALLATION.md#3-prepare-the-free-apple-account). The first installation uses a USB cable and a free Apple Account. Confirm the installed ID in **Settings → About** before relying on in-place updates. Use the same identity for subsequent builds and refresh before provisioning expires. Keep verified builds during testing for recovery and check cache compatibility before downgrading in later milestones.
