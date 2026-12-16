# PhotoKin troubleshooting

For [stable 1.0.0](https://github.com/plonzari/PhotoKin/releases/tag/v1.0.0), About should show version 1.0.0 and build 24. The experiment and stable download have identical contents. If a local file differs, verify the [versioned checksum](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa.sha256) before signing and keep the installed app in place.

For first setup, follow [Installation](INSTALLATION.md). Useful information for Codex includes the public Actions run URL, failing step and first error, or the iOS and Sideloadly versions and the signing error text. Remove email addresses, device names and identifiers, account or team IDs, Windows paths, credentials and verification codes. Avoid attaching full device logs or signing files.

## GitHub and builds

| What you see | What to check |
| --- | --- |
| GitHub Desktop says this is not a Git repository | Use **File → Add local repository…** and select the existing project folder one level above `PhotoKin`, where both `project.yml` and the hidden `.git` folder live. |
| GitHub Desktop cannot publish or the name is taken | Verify the selected GitHub.com account and owner. Use **Repository → View on GitHub** if the remote was already created. Retrying in the same local repository preserves the history. Check **History** for the intended commit. |
| Push blocked for private email | Verify your GitHub-provided `noreply` address in **File → Options → Git**. Changing the setting affects new commits. If the rejected commit itself contains a personal address, share only the generic error and have Codex help correct the unpublished commit before retrying. |
| Actions tab shows no iOS workflow | Confirm **Code → main** contains `.github/workflows/ios.yml`. If Actions are disabled, the repository owner can check **Settings → Actions → General → Actions permissions**. Source, tests, packaging and workflow changes trigger CI. Docs-only pushes use **Run workflow** if a new build is needed. |
| No **Run workflow** menu | Select **Actions → iOS** in the sidebar and verify the signed-in account has write access and `workflow_dispatch` is on the default branch. |
| Run queues, cancels, or never reaches the first step | Check recent runs for the same branch. A newer run cancels a superseded one. If the newest stays queued, check [GitHub Status](https://www.githubstatus.com/) and [GitHub's standard runner labels](https://docs.github.com/en/actions/reference/runners/github-hosted-runners). |
| Pinned Xcode missing, or no available iOS 27 iPhone simulator | Send the **Inspect toolchain and select simulator** log and run URL. Check the [xcode-27 inventory](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md). The selector uses available iOS 27 iPhone devices and prefers the 18 Pro. An image rollover may require updating the Xcode path or the runtime selection. |
| XcodeGen download, checksum or generation error | For a transient download failure, retry the same workflow. For a checksum mismatch, investigate the exact release and its published digest before changing the pin. For a generation failure, use the diagnostics to fix `project.yml`. |
| Unit/UI test or device build is red | Open **Actions → iOS → the run → Simulator tests and unsigned device build**. Expand the first red step and copy the first `error:` or XCTest failure with a few relevant lines. The final `exit code 65` alone does not identify the cause. |
| Package validation fails | Look in **Package and verify device IPA**. It reports incorrect plist values, unexpected bundle entries, executable mode, platform, deployment floor or signature errors. Pass the validator's error to Codex for review before using the package. |
| Green run without an IPA artifact | Packaging runs on PRs, but downloadable artifacts are published from `main` pushes or manual `main` runs. Open the `main` run **Summary** and scroll to **Artifacts**. If the artifact expired, run the workflow again. |
| Extracted files or checksum differ | Download the correct artifact and use **Extract All…** on the outer ZIP. Load the IPA from the extracted folder only after its hash matches. The signer needs the intact IPA, with a `.ipa` extension. |
| Stable draft preparation stops after creating a tag or draft | Open [Releases](https://github.com/plonzari/PhotoKin/releases) while signed in as the owner. If a draft exists, verify its tag, notes and assets. Use **Edit release** to attach any missing file from your SHA-256-verified copy before publishing. If only the tag exists, rerun **Prepare stable release** with the same tested artifact. A tag at another commit requires investigation before promotion. |

[GitHub Actions troubleshooting](https://docs.github.com/en/actions/how-tos/troubleshoot-workflows) · [GitHub workflow logs](https://docs.github.com/en/actions/how-tos/monitor-workflows/use-workflow-run-logs)

## Windows device pairing and signing

| What you see | What to check |
| --- | --- |
| No devices detected | Unlock the iPhone, try a different data-capable USB cable and a direct USB port, and check the device icon in iTunes. Confirm the iPhone trusted this PC. Verify that the vendor's web iTunes/iCloud packages and Apple Mobile Device Support are present. Restart Windows if the drivers were just installed. |
| You tapped **Don't Trust**, or the trust dialog never returns | On iPhone, **Settings → General → Transfer or Reset iPhone → Reset → Reset Location & Privacy** can restore the trust prompt. This also resets other location and privacy approvals. Try reconnecting first. When ready, choose only **Reset Location & Privacy** and reconnect. [Apple USB trust guide](https://support.apple.com/en-us/109054) |
| Anisette or Apple sign-in error | Confirm the latest official Sideloadly and the web components, retry once with the documented local/iTunes Anisette option, and sign in to [Apple Developer Account](https://developer.apple.com/account/) in the browser to check for pending terms. Handle 2FA privately. If the error repeats, report the numeric code and sanitized message. |
| Too many apps, devices or App IDs | Check other free development apps and devices using the account. Apple documents three active device registrations, three installed apps per device and ten App IDs with seven-day expiry. Use the same ID on each attempt and allow unused registrations to expire. |
| An existing certificate would be revoked | Stop and establish which other tool, PC or apps use it before accepting the revocation prompt. Revoking a certificate can prevent the apps it signed from launching. |
| Bundle ID taken, changed by the signer, or different in About | Retain `com.sorin.photokin` in the project and record the actual value shown in About. Many free signers can rewrite it. If the app's bundle ID changes, or Apple rejects registration, the stable-identity gate remains open. See [Identity and update verification](INSTALLATION.md#5-sign-over-usb-and-verify-the-phone). |

[Sideloadly FAQ](https://sideloadly.io/faq.html) · [Apple Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account/)

## iPhone launch, refresh and updates

| What you see | What to check |
| --- | --- |
| iOS rejects the minimum OS | Check **Settings → General → About**. PhotoKin requires iOS 27.0 or later. Rebuild on the device CI path if a simulator product was used. |
| **Developer Mode Required** or the switch seems missing | First pair and try installing the app via USB. Then check **Settings → Privacy & Security → Developer Mode**. Enable, restart and confirm after unlocking. |
| **Untrusted Developer** or **Unable to Verify App** | Open **Settings → General → VPN & Device Management**, select your own developer entry and complete the trust flow. Check the phone has internet access. If an app that previously opened stopped after about a week, try renewal of its own development profile. |
| App missing after install claims success | Search the App Library, verify you targeted the correct phone and retry opening after a normal device restart. Report the first install or launch error if it persists. |
| App opens but reports old build | Check the Actions run number and the **About → Build** value. A re-run uses the same run number. Use a new run for a different build number. If using the refresh daemon, re-enroll the latest IPA and verify which build it is refreshing. |
| Update creates another icon or replaces data | Stop repeating the installation. Compare the bundle IDs in the two About screens and confirm the account, team and signing options stayed the same. Avoid uninstalling the previous app while diagnosing. A new signing identity can prevent an in-place update. |
| Auto-refresh missed the deadline | Ensure the latest IPA is enrolled, the PC and daemon are running, and Sideloadly can see the iPhone. Use the last verified IPA for a manual USB refresh. Keep the existing app in place so the same-identity install can reuse its local data. |

[Apple Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/) · [PhotoKin update and refresh walkthrough](INSTALLATION.md#6-update-in-place-and-keep-the-app-signed)

## Candidate recovery

Keep the original ZIP and unsigned IPA. A fresh development build has its own identity and needs fresh acceptance. For expiry follow [promotion recovery](INSTALLATION.md#7-promote-a-confirmed-iphone-build). If the signer or effective ID differs, stop before installation and restore the original settings.

After permission changes check filters and selected access in Explore. Restart interrupted scans after unlocking the phone. Compatible full-access results may be reused. For a cache error free space and refresh first. Clearing removes saved analysis. Keep optional network services off when offline and use numerical results if the model is unavailable.
