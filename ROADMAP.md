# Milestone plan

**[1.0.0 build 24](https://github.com/plonzari/PhotoKin/releases/tag/v1.0.0) is released.** This sequence preserves the original milestones and acceptance targets. See [verified results](PROGRESS.md) and [unapproved proposals](FUTURE_RELEASES.md). No new milestone is active.

Follow the revised sequence below. The original milestones retain their acceptance criteria. References such as S1 point to [SPECIFICATION.md](SPECIFICATION.md). The current handoff is in [PROGRESS.md](PROGRESS.md).

## Revised sequence after the architecture audit

| Phase | Delivery | Suggested Codex model and reasoning |
| --- | --- | --- |
| R0 | Verify installation continuity and renewal on the iPhone. Use the existing verified IPA and proceed independently of R1. | GPT-6.2 Sol, medium |
| R1 | Cancel obsolete reads and reject late results on Photos scope or iCloud policy changes. Exercise delayed image and analysis callbacks in synthetic tests. | GPT-6.3 Astra, high |
| R2 | Revalidate the selected photo by ID, preserve valid navigation on routine refresh, clarify limited access and relative scores, and make burst, paging and error behavior dependable. Requires R1 and a device baseline. | GPT-6.2 Sol, high |
| R3 | Create a versioned SQLite inventory with tested migrations and transactional, authorization-aware reconciliation. | GPT-6.3 Astra, xhigh |
| R4 | Add resumable feature extraction and exact indexed seed searches across dates. Measure before adding approximate retrieval. | GPT-6.3 Astra, xhigh |
| R5 | Validate duplicate proposals with alignment and every-pair checks. Add independent thresholds, zoom and comparison. | GPT-6.3 Astra, xhigh |
| R6–R9 | Add moment, subject and appearance search, then local place and combined filters. Keep network geocoding optional. | GPT-6.3 Astra, high for R6–R7 and xhigh for R8. GPT-6.2 Sol, high for R9. |
| R10 | Add manual deletion only with separate authorization and the M9 safety checks. | GPT-6.3 Astra, xhigh |
| R11–R12 | Consider bounded local semantic refinement, then verify scale, accessibility and update durability. Start measurements in R2. | GPT-6.3 Astra, high |

The first usable release pulls the core read-only browser from M2 and an initial visual threshold search from M4 into one delivery, at the user's request. The remaining M2 browser filters, M3 durable index, M4 duplicate-specific verification and all photo changes retain their separate acceptance work.

## Shared completion criteria

- Review current official API documentation before coding. Run focused automated tests and the existing regression suite. Record results, unresolved issues and the next task. Update the six documents wherever behavior, decisions or instructions change.
- From M1, require a successful GitHub Actions run on the relevant revision with Xcode 27 simulator tests, a Release device build and unsigned package validation. Produce an installable-after-signing artifact on trusted builds. Record the run URL, revision, toolchain and artifact name. Mark blocked checks explicitly and keep the affected acceptance gate open.
- Use only synthetic fixtures in public automation. Track real-device tests separately. Do not equate simulator behavior with Photos permissions, free provisioning, Apple Intelligence availability, thermal limits or iCloud behavior on hardware.

## M0 — Research and handoff

Create the six Markdown documents. Decide the platform, initial architecture, data model, algorithms, CI and signing path. Verify the docs, references and requirement coverage locally. Record the absence of an Xcode target. No Swift, generated project, workflow or IPA in this milestone.

## M1 — Installable shell and delivery (P1–P3, U1–U6, T1–T3)

Create the XcodeGen spec, shared scheme, minimal five-tab SwiftUI shell, About, a deterministic fixture source, test targets, ignore rules and the [build workflow](README.md). Use placeholders for future content. No Photos permission or analysis yet.

**Accept when** a UI test cold-launches into Clean, checks the exact inscription, navigates every tab and checks About. A unit test verifies stable fixture identities. Inspect the IPA's identity, structure and device platform. Verify a free-account install on iPhone 18 Pro, including all five tabs, both inscriptions and the installed bundle ID in About. Confirm an in-place update retains the Settings preference, then record a refresh before expiry. Track hardware checks independently of CI. Use the [installation checklist](INSTALLATION.md).

## M2 — Read-only library and browser (D1, U5–U7, S5–S6)

Add a mockable PhotoKit reader, limited-access management, change observation, cancellable thumbnail grid, seed selection, date and authorized album filters. Show available metadata and favorite indicators. Preserve a deterministic mock launch mode for UI tests.

**Accept when** fixture tests cover first request, denial, restrictions, empty access, limited selection changes, full access, missing metadata, cloud-only photos, recycled cells and revoked access. Check on a device that limited views expose only chosen items and explain unavailable albums. No write path.

## M3 — Durable incremental scan (S8, D1, D3)

Add SQLite schema and migration tests, change reconciliation, versioned extraction, normalized image hashes, progress, pause, cancellation, resume and cache reset. Show analyzed and deferred counts.

**Accept when** restarting a partial scan yields the uninterrupted result, old callbacks cannot repopulate revoked assets, a one-photo edit invalidates its dependent features, a version bump replaces stale rows and an unchanged rescan skips extraction. Verify bounded work on a synthetic large inventory.

## M4 — Duplicate search and visual review (S1, S5, U2, U5, U8)

Deliver first end-to-end search with hash and crop proposals, Vision verification, adjustable groups, Explore results, full-screen zoom and side-by-side comparison. Keep deletion disabled.

**Accept when** known copies, resizes, recompression, crops and light edits are tested alongside low-texture images and distinct burst frames. Assert seed exclusion, stable ties, no re-extraction on threshold change and no group containing incompatible A and C even when both match B.

## M5 — Same moment and quality (S2, U2, U8)

Add time and distance features, subject evidence, compatible pose comparisons and optional Vision aesthetic and face quality ranking.

**Accept when** a burst outranks unrelated frames at the same place and time, missing dates, poses or coordinates degrade safely, and no score selects a photo. Demonstrate that changing quality order leaves similarity unchanged.

## M6 — Same subject (S3, U3, U5)

Add Vision classification, reusable visual neighbor indexes, the Subjects tab results and subject search from any seed.

**Accept when** fixture subjects across dates, lighting and viewpoints outrank unrelated backgrounds. Compare candidate recall with exact numerical search and verify no date or location gate. Run with Apple Intelligence unavailable.

## M7 — Same aesthetics (S4–S7, U4–U5)

Add color, lighting, texture and composition descriptors, the Aesthetics results and four-mode switching in Explore.

**Accept when** different subjects with similar palettes and lighting can rank together, equal quality alone is insufficient and switching modes preserves the seed and separate thresholds. Test empty and partially indexed scopes.

## M8 — Location and combined filters (S6, U7, D4)

Add local radius and place filters, embedded city captions and a disclosed opt-in reverse geocoder. Recheck provider terms, corresponding map display and free-account support before enabling MapKit.

**Accept when** date, album and location filters intersect correctly before ranking. Prove zero network lookups by default, temporary cache hits, request coalescing, eviction, offline fallback, clearing and no fabricated names. Test unavailable albums under limited access.

## M9 — Manual batch removal (D1–D3, U8)

Implement protected favorites, explicit individual selection, review, iCloud warning, fresh eligibility checks, PhotoKit submission and reconciliation. The automated writer must be a spy with no Photos access.

**Accept when** only a confirmed unchanged selection submits once with the exact IDs. Test zero submissions on cancellation, protected favorites, access loss, changed assets and unsupported deletion. Test system refusal, double taps, interrupted sessions and no retry. A separately authorized hardware check must use disposable synthetic assets only.

## M10 — Optional local semantic refinement (S7, P3, D3)

Add capability checks and bounded image prompts for selected subject and moment results. Keep numerical search complete without this feature.

**Accept when** a fake model verifies cache reuse, strict request budgets, cancellation, unsupported languages, refusal, malformed output and unavailable models. Verify on-device behavior on compatible hardware with Apple Intelligence enabled and disabled. No cloud route or entitlement.

## M11 — Scale, accessibility and update validation (S1–S8, U1–U8, P1–P3, D1–D4)

Benchmark generated 1k, 10k and 100k inventories, with real extraction on representative synthetic subsets. Record index bytes per asset, peak memory, throughput, cold and warm query latency, candidate recall at k, group precision and cancellation latency. Set measurable budgets from the first hardware baseline. Revisit shortlist size, indexing and concurrency based on results.

**Accept when** a documented iPhone 18 Pro run meets agreed budgets, handles low storage, thermal pressure and interruptions, and passes VoiceOver, Dynamic Type, offline, limited-access, cache migration, signing refresh and in-place update checks. Publish only aggregate results without private data.
