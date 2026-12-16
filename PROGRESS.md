# PhotoKin handoff

**1.0.0 build 24 · attempt 1 · 16 December 2026 · Published as Latest**

[Stable release](https://github.com/plonzari/PhotoKin/releases/tag/v1.0.0) · [PhotoKin.ipa](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa) · [SHA-256](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa.sha256) · [Promotion workflow](https://github.com/plonzari/PhotoKin/actions/runs/49718127787)

[Original experiment](https://github.com/plonzari/PhotoKin/releases/tag/experimental-24-1) · [Actions](https://github.com/plonzari/PhotoKin/actions/runs/49715451710) · [Artifact ZIP](https://github.com/plonzari/PhotoKin/actions/runs/49715451710/artifacts/16962881091) · [Source 91157115c00e1ed4b039bfb7e34cf347c59e4287](https://github.com/plonzari/PhotoKin/commit/91157115c00e1ed4b039bfb7e34cf347c59e4287)

Unsigned IPA SHA-256 `06457904ed2927cb4f87d64034b342c1f8edf9cf1324e37c6ca0b80e4f623ae0`

Xcode 27.2 built the unsigned arm64 iPhone Release and verified packaging. On iPhone 18 Pro simulator with iOS 27.2, 44 unit tests and one UI test passed with zero failures and zero skips. The owner confirmed build 24 works satisfactorily on a physical iPhone. [Stable 13](https://github.com/plonzari/PhotoKin/releases/tag/v0.2.1-build.13) remains available.

## Stable publication

On 16 December 2026 the owner authorized publication. Both unsigned build 24 downloads on Windows matched the original Actions upload byte for byte. The [promotion workflow](https://github.com/plonzari/PhotoKin/actions/runs/49718127787) verified artifact 16962881091 and tagged the tested commit. No rebuild or signing occurred. The draft, [versioned IPA](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa) and [Latest download](https://github.com/plonzari/PhotoKin/releases/latest/download/PhotoKin.ipa) matched the original. The published checksum names PhotoKin.ipa.

GitHub confirmed an immutable, public release and the [Latest redirect](https://github.com/plonzari/PhotoKin/releases/latest). All seven previous releases and their tags remained available. Later documentation commits on main do not change the tagged source.

## Build and test evidence

- Original ZIP SHA-256 `b820fd6e72694d9df01a3da387699fb8ca02c86fac7191633e8cd09e0f0e8837`, GitHub expiry 23 December 2026 at 04:15:30 UTC. Saved separately with evidence and three verified files. Matched manifest, checksum basename, GitHub digests, pinned tag and direct IPA. Eight IPA entries, expected app files, no signature command or provisioning profile. Bundle com.sorin.photokin, minimum iOS 27.0, family 1.
- Windows checks passed for Swift syntax, Python compilation and mock promotion tests, PowerShell parsing and synthetic downloads, YAML parsing, local links, ignore rules and Git whitespace. Build [23](https://github.com/plonzari/PhotoKin/actions/runs/49714067829) failed compiling a duplicate test. Removed it and isolated the picker callback. Build 24 had only App Intents metadata warnings for an unused framework.
- Synthetic simulator results included 100,000 inventory records in 0.48 seconds, top 500 of 100,000 in 0.77 seconds and 352 bytes per synthetic Appearance record. These do not establish device performance, peak memory, battery use or grouping recall.
- Coverage gaps remain for the full cross-tab UI interruption matrix, delayed image and PhotoKit outcomes, disk exhaustion and concurrent cache faults, exhaustive proposal recall, accessibility and optional network or model paths. Tests use synthetic inputs. The automated suite used fake writers. The owner gave overall device acceptance. See the [acceptance record](RELEASE_1.0_ACCEPTANCE.md) for what was individually verified.
- The 1.0 development cycle is closed. No publication blocker remains. Keep build 24 installed and renew signing as needed. Wait for a separately approved task. For a reported regression, use GPT-6.2 Sol with high reasoning. Future work must use a new version and preserve the published assets.

## Recovery

Astra recorded the owner's About confirmation for 0.2.2 build 22. We verified the unsigned package, manifest, source tag and original ZIP independently. The signed phone binary was not inspected. Local recovery branch codex/pre-1.0 at 1b4cf29 differs from d8210ca only in documentation. Private recovery copies include the Git bundle, build 22 and [stable 13](https://github.com/plonzari/PhotoKin/releases/tag/v0.2.1-build.13). For rollback review schema and signer compatibility, then sign the archived 22 IPA in place. Never uninstall. Rollback cannot undo a Photos deletion.

GitHub release immutability enabled with approval. No earlier tag or release changed.

[Astra audit](RELEASE_1.0_AUDIT.md) · [Plan](RELEASE_1.0_PLAN.md) · [Proposals only](FUTURE_RELEASES.md)

## Historical build 22 handoff

**2026-12-16 · 0.2.2 build 22 · Experimental · Hardware acceptance pending**

- [Permanent unsigned IPA](https://github.com/plonzari/PhotoKin/releases/download/experimental-22-1/PhotoKin-unsigned.ipa) · [Manifest and checksum](https://github.com/plonzari/PhotoKin/releases/tag/experimental-22-1) · [Actions run](https://github.com/plonzari/PhotoKin/actions/runs/49684361043) · [ZIP](https://github.com/plonzari/PhotoKin/actions/runs/49684361043/artifacts/16949320530)
- Source commit [d8210ca0da7255d1f54846c3cf0a14a19490bce7](https://github.com/plonzari/PhotoKin/commit/d8210ca0da7255d1f54846c3cf0a14a19490bce7), attempt 1. Windows download SHA-256 `c6460fc1b1b180cc15c1e39d02c34458a7cfbad74b548eb92d8dc8e068b0d78e` matched the manifest, checksum and release asset digest. Inspected all eight ZIP entries and plist. No profile, signature directory or user media. Bundle com.sorin.photokin, iOS 27.0, version 0.2.2 build 22.
- Xcode 27.2 unsigned iPhone compilation and package checks passed. Simulator passed 38 unit tests and one UI test with zero failures. At this handoff, device testing was pending. The owner subsequently confirmed build 22. The stable release at that time was 0.2.1 build 13. [Stable IPA](https://github.com/plonzari/PhotoKin/releases/download/v0.2.1-build.13/PhotoKin.ipa)
- Builds 15 and 16 exposed an obsolete grouping API and Swift pointer isolation errors. [17](https://github.com/plonzari/PhotoKin/actions/runs/49672861373) passed after fixes. [18](https://github.com/plonzari/PhotoKin/actions/runs/49676202252) added the inventory, radius and batch review. Build 19 exposed initializer ambiguity and isolation errors. [20](https://github.com/plonzari/PhotoKin/actions/runs/49679067580) passed after corrections. [21](https://github.com/plonzari/PhotoKin/actions/runs/49682209174) added Maps and access controls. Every green batch was archived before advancing. Both downloader modes passed on Windows using experimental 21 and stable 13.
- PROJECT_AUDIT.md was absent. Used the revised roadmap and original milestone criteria. Preserved the existing local work on search, grouping, filters and removal. Project release and installation rules remain in AGENTS.md.

## Coverage and open acceptance work

- M2–M3. Filters, burst inclusion, stale seed checks, calendar boundaries and paging are covered. A versioned SQLite cache supports resuming full-access scans and invalidation on edits, extraction changes or access loss. Limited access uses transient analysis. Missing modification dates bypass reuse. A restart revisits the inventory and reuses completed features. No persistent PhotoKit history token is used. Cache eviction can require reanalysis.
- M4–M7. Full filtered search keeps 500 best matches. Candidate groups use bounded buckets, up to 24 items per group and every-pair comparisons. Visual groups also require aligned luminance evidence. Crops, near-identical bursts, varied subject viewpoints and low-texture scenes still require broader accuracy evaluation. Quality ordering covers the first 12 matches. Numerical results work without the optional model.
- M8–M10. Offline radius, local IPTC captions, per-view Apple Maps consent and temporary result, explicit batch review and local-only model comparisons are implemented. Automated deletion tests use a fake. Real deletion is unverified and requires separately authorized disposable fixtures. Map responses, iCloud, Apple Intelligence availability, model accuracy and cancellation on hardware remain open.
- M11. Simulator elapsed seconds at 1k / 10k / 100k were 0.009 / 0.042 / 0.440 for in-memory inventory and 0.010 / 0.082 / 0.828 for top-500 merging. IDs matched exhaustive ranking at every size. Three generated Vision extractions took 2.53 s. On-disk synthetic appearance rows used 352 bytes per asset. Two 1k read passes after reopening took 0.094 and 0.077 s. These exclude real library I/O. Group recall, precision, peak memory, cancellation latency and thermal budgets are not established.
- **Next task** — R12 device and accuracy validation with GPT-6.3 Astra, xhigh. Use [installation and device checks](INSTALLATION.md#10-validate-the-expanded-experimental-build). Prioritize in-place update, limited access, background interruption, cache migration, low storage, VoiceOver, Dynamic Type and signing renewal. Confirm the exact unsigned hash before any stable promotion.

## Historical baseline through build 14

The existing checkout is on `main` and tracks `origin/main` at [plonzari/PhotoKin](https://github.com/plonzari/PhotoKin). All six M0 documents were present as local files when M1 began. The first commit, `547e829ed4146c847bc6fbca8451f3926c40b0ff`, includes them and uses a GitHub `noreply` author address.

## R1 and release management

- R2 work in progress for 0.2.2 keeps an unchanged full-access search open on foreground activation. Limited access and pending changes still trigger conservative revalidation. The browser explains limited scope and results identify scores as relative. Focused foreground tests cover unchanged full access, a pending change, limited selection changes and revocation. The remaining R2 tasks and all later milestones remain open. Hardware validation for this change is pending.
- [Build 14](https://github.com/plonzari/PhotoKin/actions/runs/49626393506) passed simulator tests, the unsigned device build, package validation and artifact upload on `9a5a780277bc64a6c556dd3fe788d5ab7664003b`. [PhotoKin-unsigned-14-1](https://github.com/plonzari/PhotoKin/actions/runs/49626393506/artifacts/16921883364) expires on December 22, 2026. Device testing remains open.
- Further local M2/R2 work includes all burst assets consistently when fetching and loading, rejects a seed whose index now identifies a different photo, and rounds displayed similarity down to avoid showing 100% for a result excluded by a 100% cutoff. The focused tests and these local changes have not been run on Xcode. Build 14 covers the earlier commit only. These changes remain uncommitted for the requested batch.
- Added synthetic boundary cases for paging and the candidate window at 0, 119, 120, 121, 201 and 202 assets. A stale search seed now reports that the seed cannot be analyzed rather than suggesting that another photo is needed. Xcode verification is pending.
- Local M2 work also adds an inclusive calendar-day filter and an authorized user-album picker. PhotoKit applies their intersection before paging and seed comparison. Limited access clears album selection. Photos with missing dates are excluded when a date range is selected. Added synthetic intersection and date boundary tests. These changes still require compilation and device checks.
- Added a side-by-side comparison reachable from a match preview and a delayed-read test for a filter change. Both comparison images use the existing scoped read and cancellation path. This is part of M4 review, and zoom, duplicate verification and grouping remain open.

- The [revised sequence](ROADMAP.md#revised-sequence-after-the-architecture-audit) starts with R0 device continuity in parallel with R1 invalidation. The next engineering task after R1 CI and the device baseline is R2 browser reliability, using GPT-6.2 Sol with high reasoning.
- R1 shares the persisted iCloud switch across tabs. Photos scope and policy changes cancel pending image requests. Thumbnails, previews and search reject work from obsolete scopes, including analysis that returns late. A policy change clears previous matches and requires a deliberate search or preview restart.
- The [public repository](https://github.com/plonzari/PhotoKin) uploads the successful development run's original IPA, checksum and build metadata. Stable promotion verifies the exact IPA against the run attempt and prepares a draft for review after owner confirmation.
- Local checks passed for the Windows downloader's checksum and overwrite handling, seven mocked promotion cases covering the original run attempt, checksum and tag, and Markdown links. The [live promotion run](https://github.com/plonzari/PhotoKin/actions/runs/49621967454) prepared the verified draft.
- [Run 12](https://github.com/plonzari/PhotoKin/actions/runs/49612908406) verified the unsigned iPhone package for `0.2.1` build `12` on `f3a0c37c9cc4e925c8ecc682c49893c2908d8f86` with Xcode 27.2. GitHub cancelled its simulator step when the follow-up revision superseded it. [Run 13 attempt 1](https://github.com/plonzari/PhotoKin/actions/runs/49613646906/attempts/1) ended before GitHub assigned a macOS runner.
- [Run 13 attempt 2](https://github.com/plonzari/PhotoKin/actions/runs/49613646906/attempts/2) passed on `d28afdac405c24a75b693664c63870e13ffde90a`. Xcode 27.2 compiled the unsigned arm64 iPhone Release build. The iPhone 18 Pro simulator on iOS 27.2 passed 11 tests (15 cases including parameterized inputs), with zero failures and zero skips. Device package validation and artifact upload passed.
- [PhotoKin-unsigned-13-2](https://github.com/plonzari/PhotoKin/actions/runs/49613646906/artifacts/16917572553) was the experimental baseline for stable promotion. The downloaded ZIP matched GitHub's archive digest. Its build manifest and IPA plist matched the commit, attempt, app identity, version and build. The unsigned IPA SHA-256 `e8dd6505faa7b79ad561bb7aec4ad6e2888601f2fbeb49b4e2e27cc94e7599f3` matched both the CI package log and included checksum. The artifact expires on December 22, 2026.
- The owner confirmed installing and testing this exact build on a physical iPhone 18 Pro and reported that it works. Specific Photos and iCloud scenarios, in-place installed identity and preference continuity, and signing renewal still need separate evidence. [Device checklist](INSTALLATION.md#8-verify-photos-access-and-icloud-changes-on-iphone)
- Published [v0.2.1-build.13](https://github.com/plonzari/PhotoKin/releases/tag/v0.2.1-build.13) at the tested commit and verified the Latest redirect at the time. Downloaded [PhotoKin.ipa](https://github.com/plonzari/PhotoKin/releases/download/v0.2.1-build.13/PhotoKin.ipa) and checked its bytes against the original CI SHA-256 and the published checksum. [Stable promotion](INSTALLATION.md#7-promote-a-confirmed-iphone-build)

## PhotoKin 0.2.0

The user moved read-only browsing, visual search and its adjustable threshold into one release while the original signing acceptance remains tracked below. Version `0.2.0` implements on-demand Photos permission, selected and full access, a paged gallery, image previews, and a single on-device Vision search over up to 200 accessible photos near the chosen seed in capture-date order. The threshold persists and filters computed matches immediately. Optional iCloud downloads start off. The source and unsigned bundle ID stay `com.sorin.photokin`.

The app implements no photo mutations. Separate search modes, date and album filters, durable indexing and Google Photos integration remain future work. Added comparison ranking tests and extended the synthetic UI test to check a known match at a strict threshold. Local checks covered the staged diff, bundle identity, no PhotoKit mutation calls, and synthetic IPA validation.

[Run 7](https://github.com/plonzari/PhotoKin/actions/runs/49488352551) found a missing PhotosUI import for the limited library picker. [Run 8](https://github.com/plonzari/PhotoKin/actions/runs/49488682179) built and validated the unsigned device package. The simulator reached the slider and failed to locate the expected match row. [Run 9](https://github.com/plonzari/PhotoKin/actions/runs/49490202054) built the device package again, then timed out launching the UI test. CI now boots the selected simulator before testing and the generated test scheme runs without attaching the debugger.

[Run 10](https://github.com/plonzari/PhotoKin/actions/runs/49491683970) completed simulator startup and ran the search. The test's simulated drag set the cutoff to 100%, where the synthetic match was filtered out. The updated test moves the slider away from the endpoint and identifies the expected photo by name. Vision distances within 0.001 now map to a score of 100% to absorb small numerical variation.

[Run 11](https://github.com/plonzari/PhotoKin/actions/runs/49492721505) passed on `b82e7ee8d4054d9c5883518b8e482a2d308fec82` using Xcode 27.2 and the iPhone 18 Pro simulator on iOS 27.2. Four tests passed, zero failed and zero were skipped. The UI test selected a synthetic photo, changed the threshold and found the known match. The unsigned arm64 iPhone Release build completed.

[PhotoKin-unsigned-11-1](https://github.com/plonzari/PhotoKin/actions/runs/49492721505/artifacts/16857331952) was downloaded and extracted into Downloads. The IPA SHA-256 `a5c0303a9b3b34c68b323f58946afa5c67e220f6b13c0f86431e651540fa121c` matched CI and the included checksum. The downloaded app was independently checked for its unsigned iPhone executable, `com.sorin.photokin`, version `0.2.0`, build `11` and the Photos permission configuration.

On the iPhone, install build 11 with the existing Sideloadly setup. In Clean, tap Browse Photos, grant selected or full access, pick a photo and move the Similarity slider. Real-library permission transitions, performance and match quality require hardware evidence.

## M1 work

- M1 delivered the five native tabs, both inscriptions, the icon, a deterministic sample list, and Settings → About with version, build and effective bundle ID. The favorite-protection preference defaults to on.
- [project.yml](project.yml) defines Swift 6, iOS 27.0, iPhone, `com.sorin.photokin` and the shared PhotoKin scheme. [Tests](Tests) contain a Swift Testing fixture identity test and an XCTest UI navigation and dedication test.
- [The iOS workflow](.github/workflows/ios.yml), [CI scripts](Scripts) and [.gitignore](.gitignore) define a standard Xcode 27 ARM64 runner, checksum-pinned XcodeGen, simulator selection, Release device build, unsigned package inspection and artifact output. The build number is the workflow run number. Each upload has a seven-day retention period.
- [README.md](README.md), [ARCHITECTURE.md](ARCHITECTURE.md) and [ROADMAP.md](ROADMAP.md) describe the implemented shell and delivery. [INSTALLATION.md](INSTALLATION.md) and [TROUBLESHOOTING.md](TROUBLESHOOTING.md) cover the Windows and iPhone steps.

## M1 evidence and acceptance

| Check | Result |
| --- | --- |
| Runner inventory and tools | GitHub lists `xcode-27` as a standard hosted runner. Its inventory includes Xcode 27.2 and iPhone 18 Pro simulators on iOS 27.0 and 27.2. XcodeGen 2.49.1 asset digest and the two action release commits were reviewed. See [CI references](README.md#github-actions-build-contract). |
| Local validation | Windows checks passed for synthetic simulator selection, the 1024 px icon, Markdown links, public file review and IPA validation with mocked macOS tools. The package requires `UIDeviceFamily` to equal `[1]`. |
| GitHub repository and revision | [plonzari/PhotoKin](https://github.com/plonzari/PhotoKin) is public. |
| XcodeGen project generation and Swift/XCTest compilation | Passed on `381696e66801b294db6ed5da527797e84bcb49fe` in [Actions run 5](https://github.com/plonzari/PhotoKin/actions/runs/49451376761) with Xcode 27.2. The iPhone 18 Pro simulator on iOS 27.2 reported 2 tests passed, 0 failed and 0 skipped. The unsigned iPhone Release build completed. |
| IPA validation and downloadable artifact | [PhotoKin-unsigned-5-1](https://github.com/plonzari/PhotoKin/actions/runs/49451376761/artifacts/16838925943) was uploaded in run 5 with seven-day retention. [Package log](https://github.com/plonzari/PhotoKin/actions/runs/49451376761/job/152225475355#step:6:12) reports version `0.1.0`, build `5`, ID `com.sorin.photokin`, unsigned arm64 iPhoneOS and an app bundle containing the executable, Info.plist, PkgInfo, Assets.car and two generated icon PNGs. The IPA SHA-256 is `52ae77d6ce00919070ae64280dfa9f02c2ab32bf54e6bc52e1ac84cbf8bc2242`. |
| In-place update test IPA | [Actions run 6](https://github.com/plonzari/PhotoKin/actions/runs/49454904121) on `8f99facdd86a19c305c3cce4be586ac79d4a1bf2` passed two simulator tests and validated the unsigned iPhone Release IPA with ID `com.sorin.photokin`. [PhotoKin-unsigned-6-1](https://github.com/plonzari/PhotoKin/actions/runs/49454904121/artifacts/16838729469) was downloaded and extracted on Windows. The IPA SHA-256 matched the package log and checksum file, `fe8c1db4a6e9308b656fdb3f027076271697e14486043a7e2e400656e5c514d2`. Build 6 has the same app source as build 5. |
| iPhone 18 Pro | The user confirmed that PhotoKin opens, all five tabs function, and both inscriptions appear. The first install showed an added bundle ID suffix in About. The user installed and launched build 6. Retention of the full installed ID and Settings preference across the update and a successful renewal remain unverified. |

### Earlier CI attempts

[Run 1](https://github.com/plonzari/PhotoKin/actions/runs/49444109567/job/152200675308#step:7:12) passed simulator tests and rejected a generated iPad icon during packaging. [Run 2](https://github.com/plonzari/PhotoKin/actions/runs/49447604164) revealed a built `UIDeviceFamily` of `[1, 2]`. [Run 3](https://github.com/plonzari/PhotoKin/actions/runs/49448925496) still generated that icon after moving the setting to the app target. [Run 4](https://github.com/plonzari/PhotoKin/actions/runs/49449223102) verified the package with `UIDeviceFamily = [1]`, then Xcode timed out launching the app in the UI test. The same revision passed all checks on a fresh runner in run 5.

### Remaining M1 steps

1. Finish verifying the [in-place update](INSTALLATION.md#6-update-in-place-and-keep-the-app-signed). Confirm that build 6 used the same installed ID and kept the changed Settings preference. Keep the existing app on the phone.
2. Verify renewal before expiry. The exact installed bundle ID criterion remains open even if the signer-assigned ID proves repeatable. Carrying forward a signer-assigned ID for installed development builds requires the user's approval.
3. Use the existing verified IPA to establish R0 device continuity. The user moved the first browser and visual search release ahead of these delivery checks.

### Requested follow-ups

- Add a similarity slider alongside the results for each search mode as that mode becomes available, starting with duplicates in M4. Keep independent thresholds so one mode's adjustment leaves the others alone.
- For Google Photos, copies the user saves to Apple Photos can enter the normal PhotoKit flow. A direct integration would require a separately scoped Google Photos Picker workflow for items the user selects. Google's Library API only lists app-created media, and its developer policy restricts general-purpose gallery substitutes. [Google Photos API changes](https://developers.google.com/photos/support/updates) · [Google Photos developer policy](https://developers.google.com/photos/support/api-policy)

## M0 evidence

M0 established the [requirements](SPECIFICATION.md), [technical proposal and Apple references](ARCHITECTURE.md), [ordered acceptance plan](ROADMAP.md), [Windows guide](README.md) and [agent instructions](AGENTS.md).

| Check | M0 result |
| --- | --- |
| Documentation validation | Passed local Python checks for six documents, Markdown headings, fences and tables, 27 internal links, 26 requirement IDs mapped to the roadmap, ordered M0–M11 headings, four modes, five tabs, bundle ID and inscription. |
| Reference validation | Checked the destinations of 37 distinct external references. Replaced an inaccessible iCloud guide link with Apple's iPhone deletion instructions. |
| Research | Reviewed Apple's API and account documentation, GitHub's runner inventory, XcodeGen releases and Sideloadly guidance. Links are beside each decision in the architecture and README. |
| GitHub Actions compilation and tests | Not run. No remote, workflow or build target exists in M0. The first compilation gate is M1. No run URL or artifact exists. |
| Device and signing | Unverified. Check the effective bundle identifier, seven-day provisioning, launch, refresh and in-place update using a free account in M1. |

## Decisions to preserve

- Target iOS 27.0 and optimize for iPhone 18 Pro. Keep `com.sorin.photokin` stable. Display `Inspired by Nicu` on Clean and in Settings → About.
- Use native SwiftUI, PhotoKit and versioned local SQLite features. Each mode has an independent numerical path. Optional on-device image prompts are bounded. No Private Cloud Compute or external inference.
- Protect favorites and require explicit selection, iCloud warning, confirmation and revalidation. No deletion until M9. Keep data and credentials out of the public repository.

## Risks to revisit

1. Hosted toolchains and simulators rotate. Recheck the `xcode-27` inventory and XcodeGen compatibility in M1. Confirm that Sideloadly preserves the required identifier. The third-party install path is untested.
2. Limited access excludes user albums. Test permission transitions on device. PhotoKit availability and iCloud downloads may delay coverage.
3. Measure Vision print compatibility across updates, false positives on crops and bursts, candidate recall and memory before fixing thresholds. Synthetic fixtures alone cannot establish real-world accuracy.
4. Confirm applicable Maps terms before displaying network-derived place names. Use local names for map-free cards and temporary caching for permitted lookups. Test Apple Intelligence capability and local fallback on hardware.
