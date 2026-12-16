# PhotoKin 1.0.0 release notes

**1.0.0 build 24 · attempt 1 · 16 December 2026 · Published as Latest**

[Stable release](https://github.com/plonzari/PhotoKin/releases/tag/v1.0.0) · [PhotoKin.ipa](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa) · [SHA-256](https://github.com/plonzari/PhotoKin/releases/download/v1.0.0/PhotoKin.ipa.sha256) · [Promotion workflow](https://github.com/plonzari/PhotoKin/actions/runs/49718127787)

[Original experiment](https://github.com/plonzari/PhotoKin/releases/tag/experimental-24-1) · [Actions](https://github.com/plonzari/PhotoKin/actions/runs/49715451710) · [Artifact ZIP](https://github.com/plonzari/PhotoKin/actions/runs/49715451710/artifacts/16962881091) · [Source 91157115c00e1ed4b039bfb7e34cf347c59e4287](https://github.com/plonzari/PhotoKin/commit/91157115c00e1ed4b039bfb7e34cf347c59e4287)

Unsigned IPA SHA-256 `06457904ed2927cb4f87d64034b342c1f8edf9cf1324e37c6ca0b80e4f623ae0`

Xcode 27.2 built the unsigned arm64 iPhone Release and verified packaging. On iPhone 18 Pro simulator with iOS 27.2, 44 unit tests and one UI test passed with zero failures and zero skips. The owner confirmed build 24 works satisfactorily on a physical iPhone. [Stable 13](https://github.com/plonzari/PhotoKin/releases/tag/v0.2.1-build.13) remains available.

Find possible duplicates, moments, subjects and similar compositions. Filter by date, album or location, compare photos side by side and inspect details with zoom. Optional local quality estimates and supported Apple Intelligence comparisons never select items.

## Changes since stable build 13

- Searches cover the accessible filtered library. Four thresholds are saved independently. Full access permits reuse of compatible local analysis after interruption.
- Removal requires explicit picks, loaded review images and a fresh batch check. Changes to scope or protection close stale reviews. Favorites start protected. Deletions can sync across devices and affect Shared Library participants.
- Photo-derived centers clear when library access becomes uncertain. Invalid cached descriptors are discarded. Grouping limits candidate work and supports pausing comparisons. On-device ordering can be switched off.
- Release verification checks the original Actions ZIP, metadata and IPA hash. Signing stays on Windows.

## Limits and installation

Search shows at most 500 matches. Grouping is approximate, with up to 64 candidates per key and 24 members per group. Missing metadata, limited permission, cloud-only photos and unsupported models reduce coverage. Clearing or losing the cache requires new analysis. A restart can reuse results but does not restore an exact scan position.

Inference is local. Optional iCloud downloads may use cellular data. Opt-in Apple Maps lookup sends coordinates to Apple. Maps also uses the network.

Use iOS 27 or later. Verify the original unsigned IPA, sign with Sideloadly and preserve the account, team and effective identifier for an in-place update. Keep the existing installation. See [installation](INSTALLATION.md) and [build evidence](PROGRESS.md). The release uses the original build 24 bytes. If that build is already installed, keep it and renew signing as usual.
