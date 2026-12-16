# PhotoKin 1.0.0 acceptance

**Accepted and published · 16 December 2026 · 1.0.0 build 24, attempt 1**

[Stable release](https://github.com/plonzari/PhotoKin/releases/tag/v1.0.0) · [PhotoKin.ipa](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa) · [SHA-256](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa.sha256)

The owner confirmed satisfactory operation on a physical iPhone and authorized stable publication. Both downloaded build 24 IPAs matched the original unsigned artifact. The checklist below preserves the test protocol. Unchecked items indicate missing or partial evidence.

Pre-update baseline confirmed by the owner at **0.2.2 build 22**. [Experimental archive](https://github.com/plonzari/PhotoKin/releases/tag/experimental-22-1) · [Stable 13](https://github.com/plonzari/PhotoKin/releases/tag/v0.2.1-build.13) · [Implementation gates](RELEASE_1.0_PLAN.md)

Keep the full installed ID, account, screenshots, photos, locations and logs private. No uninstall, no intermediate installs and no automatic deletion.

## Engineering evidence

See [evidence and remaining coverage gaps](PROGRESS.md). Unchecked engineering items include partial coverage.

- [x] Independently preserve 22 and 13. Review the staged diff, secrets, pins, links and script tests. Verify synthetic launch cannot write to Photos.
- [ ] **Automation** passes access transitions, stale callbacks, missing metadata, image failures, exact selection, cancellation, favorite protection, two submissions racing, refusal, uncertain outcome and no retry. Only fake writers.
- [ ] **Analysis** passes four-mode scores, strict cutoffs, seed exclusion and exact top 500, duplicate decoys, real posting keys, incompatible A–B–C, bounded weak labels, quality/model fallback, map consent and no stale GPS.
- [ ] **Persistence** passes populated upgrade, partial scan/reopen parity, one edit, filtered reconciliation, version change, corrupt/full storage, purge, late saves and retained preferences. Review synthetic 1k/10k/100k measurements and cancellation.
- [x] **CI** confirms Xcode 27 simulator unit and UI totals, zero failures and reviewed skips. Separately verify unsigned Release device build, arm64, iPhone only, iOS 27.0, `com.sorin.photokin`, version 1.0.0 and increasing build. Inspect IPA contents and absence of signing material.
- [x] **Archive** matches the specific successful main push and attempt. Save original ZIP, API digest, run summary, manifest, checksum and IPA privately before expiry. Compare experimental assets, verify prerelease status and immutability. Latest and build 22 remain unchanged.

| Record once for this candidate | Verified value |
| --- | --- |
| Version / build / attempt | 1.0.0 / 24 / 1 |
| Full source commit and run URL | [91157115c00e1ed4b039bfb7e34cf347c59e4287](https://github.com/plonzari/PhotoKin/commit/91157115c00e1ed4b039bfb7e34cf347c59e4287) · [run](https://github.com/plonzari/PhotoKin/actions/runs/49715451710) |
| Xcode, simulator OS, unit/UI totals and skips | Xcode 27.2 · iPhone 18 Pro simulator 27.2 · 44 unit + 1 UI passed · 0 skipped |
| Unsigned device build / package outcome | Release and packaging passed |
| Artifact ID, URL, ZIP SHA-256, expiry | [16962881091](https://github.com/plonzari/PhotoKin/actions/runs/49715451710/artifacts/16962881091) · b820fd6e72694d9df01a3da387699fb8ca02c86fac7191633e8cd09e0f0e8837 · 2026-12-23 04:15:30 UTC |
| Pinned experimental release / unsigned IPA SHA-256 | [experimental-24-1](https://github.com/plonzari/PhotoKin/releases/tag/experimental-24-1) · 06457904ed2927cb4f87d64034b342c1f8edf9cf1324e37c6ca0b80e4f623ae0 |
| Device acceptance | Confirmed 16 December 2026. Phone OS, signer continuity and individual test outcomes were not separately reported. |

## Original Windows and iPhone checklist

- [ ] **Before signing**, note About build 22 and the full effective ID privately. Leave Protect favorites on. Set a non-default similarity threshold. Prepare disposable copies, a favorite and an unrelated image. Include a burst, Live Photo and GPS example if available.
- [ ] **Update once.** Run `Get-FileHash -Algorithm SHA256 -LiteralPath .\PhotoKin-unsigned.ipa` in the candidate folder. Match all 64 digits against the recorded hash and checksum. Keep that file. [Sign locally](INSTALLATION.md#5-sign-over-usb-and-verify-the-phone) with the same Sideloadly account, team and options. Install over 22. Stop on a changed ID, second icon or lost settings.
- [ ] **Launch.** Verify 1.0.0, intended build, identical installed ID, threshold, iCloud setting and favorite protection. Visit all five tabs. Check **Inspired by Nicu** on Clean and in Settings → About.
- [ ] **Full access first, if granted.** Check existing analysis reuse before reducing access. Combine date, album and offline radius. Pause, resume, leave and reopen during analysis. Cancel and retry grouping. Check progress, reuse, responsiveness, heat and unchanged foreground navigation.
- [ ] **Compare.** Use one seed in all modes. Try independent thresholds, likely copies versus distinct burst frames, missing metadata, zoom reset and side-by-side labels. Quality and optional model review must preserve scores and selection. Restore similarity order.
- [ ] **Rehearse removal.** Start empty. Select disposable nonfavorites manually. Check both comparison sides, identifiable images, count, component and iCloud warnings. Protected favorites and unavailable images must block submission. Cancel confirmation. Change a filter or edit a test item and check stale review is blocked. Photos must remain unchanged by PhotoKin.
- [ ] **Optional services.** Start offline with downloads off. Check cloud-only feedback and numerical fallback. If desired, allow iCloud then opt out mid-request. Separately consent to Maps for a non-sensitive test location, verify map plus place and clear it. Try supported local AI and cancel.
- [ ] **Change access.** Switch to selected photos, remove the seed from that selection, then revoke access and return. Check no previous preview, group, selection, album or derived coordinates remain. Confirm denial guidance. Restore preferred access. Reduced access can purge cached analysis.
- [ ] **Finish.** Check VoiceOver on favorite, selection and comparison controls, large text and dark mode. Clear cached analysis after reuse checks. Photos and preferences remain intact. Record low-storage, thermal or renewal observations without forcing them. Keep the same IPA for normal renewal.

**Real deletion is excluded by default.** Only with separate permission, use newly created disposable synthetic photos and no shared-library items. Check system cancellation first. If authorized to complete a fresh review, verify exact items and unaffected controls in Photos afterward. Never retry an uncertain outcome. Never empty Recently Deleted. Report untested real writes explicitly.

## Decision and promotion

- [x] The owner confirmed build 24 on a physical iPhone and authorized publication. The unsigned SHA-256 was independently verified on Windows.
- [x] The [stable workflow](https://github.com/plonzari/PhotoKin/actions/runs/49718127787) tagged the original source commit and created the draft. The draft IPA and checksum were downloaded and verified before publication.
- [x] [Latest](https://github.com/plonzari/PhotoKin/releases/latest) resolved to v1.0.0. Both public IPA download routes returned the original bytes. The release is immutable and previous releases remain available.
