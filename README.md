# PhotoKin

PhotoKin is a native iPhone app for finding and comparing similar photos. It analyzes photos on the device. The main screen and About both say **Inspired by Nicu**.

**[PhotoKin 1.0.0 build 24](https://github.com/plonzari/PhotoKin/releases/tag/v1.0.0) is the latest stable release.** The owner confirmed it on a physical iPhone. If build 24 is already installed, no update is needed.

[Download PhotoKin.ipa](https://github.com/plonzari/PhotoKin/releases/latest/download/PhotoKin.ipa) · [Download checksum](https://github.com/plonzari/PhotoKin/releases/latest/download/PhotoKin.ipa.sha256) · [Release notes](RELEASE_NOTES.md)

- **Clean** suggests possible copies and photos of the same moment. **Subjects** groups shared labels. **Aesthetics** compares color and layout.
- **Explore** combines dates, albums and location. Pick a seed for Visual, Moment, Subject or Appearance search. Compare side by side, zoom, adjust thresholds or try optional local quality and model review.
- **Settings** controls iCloud downloads, favorite protection and cached analysis. **About** shows the installed version, build and bundle ID.

Scores are relative. Search keeps up to 500 matches and bounded grouping can miss pairs. Limited access restricts coverage and disables persistent reuse. Local cache entries can be evicted. Downloads and Apple Maps lookup start off. Maps lookup sends coordinates to Apple when requested. Inference stays on the iPhone. Removal requires selection, image review, confirmation and Photos approval. It can affect iCloud, shared libraries and other devices.

**Updating from Windows** requires iOS 27 or later. [Verify the IPA and sign in place with Sideloadly](INSTALLATION.md#6-update-in-place-and-keep-the-app-signed). Keep the existing app installed and preserve the effective identifier, account and team. See [release notes](RELEASE_NOTES.md) and [device acceptance](RELEASE_1.0_ACCEPTANCE.md).

| Start here | Use it for |
| --- | --- |
| [Progress](PROGRESS.md) | Current state, evidence, blockers and next task |
| [Roadmap](ROADMAP.md) | Milestones and acceptance tests |
| [Specification](SPECIFICATION.md) | Product, privacy and delivery requirements |
| [Architecture](ARCHITECTURE.md) | Apple API references, algorithms, storage and repository layout |
| [Installation](INSTALLATION.md) | Download an IPA, sign, install, update and promote a tested build |
| [Troubleshooting](TROUBLESHOOTING.md) | GitHub, build, signing and device problems |
| [Agent instructions](AGENTS.md) | Working agreement for future Codex sessions |

## Windows 11 setup

1. Use the existing [plonzari/PhotoKin repository](https://github.com/plonzari/PhotoKin). For a fresh checkout, use **Code → HTTPS** with **File → Clone repository** in GitHub Desktop or `git clone https://github.com/plonzari/PhotoKin.git`. In PowerShell, inspect `git status --short --branch` and `git remote -v`.
2. Keep changes on a branch for review. Review source, commit metadata and CI outputs before publishing. Keep personal photos, real metadata, app databases, device logs, signing material, Apple Account credentials and verification codes off GitHub.
3. Edit `project.yml` and Swift sources in Windows. The workflow generates the Xcode project on macOS. Project files, DerivedData, result bundles, packages and local signing files are ignored by Git.

## GitHub Actions build contract

The [iOS workflow](.github/workflows/ios.yml) uses `xcode-27`, a standard arm64 runner with free standard runner usage for public repositories. As of 2026-12-15 its inventory lists Xcode 27.2 and iPhone 18 Pro simulators on iOS 27.0 and 27.2. Check the current inventory and SDK matrix before changing the pin. [GitHub runner inventory](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) · [Standard runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) · [Apple SDK matrix](https://developer.apple.com/xcode/system-requirements/)

1. Relevant main pushes build separately and archive a prerelease. Superseded PR runs can cancel. Only the archive job receives release write access.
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
6. It runs the unit and UI tests against the selected simulator. Successful `main` builds upload the IPA, checksum and `build.json` for seven days. The run summary links to the ZIP and records the version, build, commit and hash. Simulator diagnostics stay on the runner. Record test totals and device evidence separately in [Progress](PROGRESS.md). [Workflow artifacts](https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts)

## Get an IPA on Windows

Get the stable build from [Latest release](https://github.com/plonzari/PhotoKin/releases/latest) or [Download PhotoKin.ipa](https://github.com/plonzari/PhotoKin/releases/latest/download/PhotoKin.ipa). Find older builds in [Releases](https://github.com/plonzari/PhotoKin/releases). To download and verify the latest stable IPA in PowerShell, run `.\Scripts\Get-PhotoKin.ps1` from the checkout. Use `-Destination` if an IPA with the same filename already exists in Downloads.

For an experimental build, open [Actions → iOS](https://github.com/plonzari/PhotoKin/actions/workflows/ios.yml), open the green `main` run for the commit you want, and select the ZIP under **Summary → Artifacts**. Extract the outer ZIP and keep the IPA and checksum. Compare the output below with `PhotoKin-unsigned.ipa.sha256` before signing. [GitHub artifact download](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\PhotoKin-unsigned.ipa
```

The normal cycle is to commit and push source, download the CI artifact, install it with Sideloadly, then [promote those exact bytes](INSTALLATION.md#7-promote-a-confirmed-iphone-build) after confirming the build on your iPhone. Save the original ZIP and hash before the artifact expires. The app version comes from `project.yml` and the build number from the iOS Actions run number. **Settings → About** shows both. Reruns keep the build number and get a new attempt number. Use the artifact URL and SHA-256 to distinguish them.

## Free Apple Account limits

[Apple's Personal Team documentation](https://developer.apple.com/help/account/basics/about-your-developer-account) describes personal testing through Xcode. [Sideloadly](https://sideloadly.io/) is a separate third-party signing tool.

| Limit | Consequence |
| --- | --- |
| Up to 10 App IDs and 3 registered devices, with seven-day expiry | Keep one stable identifier and avoid unnecessary extensions or test identities. |
| Up to 3 installed apps per device under free provisioning | Allow a free slot for PhotoKin. |
| Provisioning profiles expire seven days after issuance | Refresh before expiry, for example on day six. An expired app may stop opening until re-signed. |
| Personal testing and limited capabilities | No App Store or TestFlight delivery on this path. Avoid paid capabilities, including CloudKit sync. iCloud Photos is managed by Photos. |

## Sign, install and update on iPhone

Follow the [Windows and iPhone checklist](INSTALLATION.md#3-prepare-the-free-apple-account). The first installation uses a USB cable and a free Apple Account. Confirm the installed ID in **Settings → About** before relying on in-place updates. Use the same identity for subsequent builds and refresh before provisioning expires. Keep verified builds during testing for recovery and check cache compatibility before downgrading in later milestones.

### Permanent downloads

[Latest confirmed build](https://github.com/plonzari/PhotoKin/releases/latest) · [Unsigned stable IPA](https://github.com/plonzari/PhotoKin/releases/latest/download/PhotoKin.ipa) · [Experimental archives](https://github.com/plonzari/PhotoKin/releases)

Successful iOS builds from main pushes archive the same tested package under experimental-BUILD-ATTEMPT. Check build.json for the source revision and SHA-256. Only owner-confirmed hardware builds qualify for stable promotion.

### Windows downloads

The first command downloads Latest. The second downloads the archived experiment that supplied the same build 24 bytes. The script checks SHA-256 and refuses to overwrite a file. Use a fresh destination on repeat downloads.

```powershell
.\Scripts\Get-PhotoKin.ps1 -Destination .\build\stable
.\Scripts\Get-PhotoKin.ps1 -Tag experimental-24-1 -Destination .\build\experimental
```

[Install and update on iPhone](INSTALLATION.md). [See the latest tested revision and limitations](PROGRESS.md).
