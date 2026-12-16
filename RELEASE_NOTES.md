# PhotoKin 1.0.0 release candidate

Find possible duplicates, moments, subjects and similar compositions. Filter by date, album or location, compare photos side by side and inspect details with zoom. Optional local quality estimates and supported Apple Intelligence comparisons never select items.

## Changes since stable build 13

- Searches cover the accessible filtered library. Four thresholds are saved independently. Full access permits reuse of compatible local analysis after interruption.
- Removal requires explicit picks, loaded review images and a fresh batch check. Changes to scope or protection close stale reviews. Favorites start protected. Deletions can sync across devices and affect Shared Library participants.
- Photo-derived centers clear when library access becomes uncertain. Invalid cached descriptors are discarded. Grouping limits candidate work and supports pausing comparisons. On-device ordering can be switched off.
- Release verification checks the original Actions ZIP, metadata and IPA hash. Signing stays on Windows.

## Limits and installation

Search shows at most 500 matches. Grouping is approximate, with up to 64 candidates per key and 24 members per group. Missing metadata, limited permission, cloud-only photos and unsupported models reduce coverage. Clearing or losing the cache requires new analysis. A restart can reuse results but does not restore an exact scan position.

Inference is local. Optional iCloud downloads may use cellular data. Opt-in Apple Maps lookup sends coordinates to Apple. Maps also uses the network.

Use iOS 27 or later. Verify the original unsigned IPA, sign with Sideloadly and preserve the account, team and effective identifier for an in-place update. Keep the existing installation. See [installation](INSTALLATION.md) and [build evidence](PROGRESS.md). Stable publication requires separate hardware confirmation.
