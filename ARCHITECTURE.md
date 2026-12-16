# PhotoKin technical design

## Stable 1.0.0 build 24

Schema 2 and the extraction recipe remain compatible. A pending purge survives a superseding reload. Reads validate descriptor shape and range. Subject postings include the extraction floor and empty keys cannot trigger exhaustive comparison. Review tracks the original scope, generation, ordered snapshots and displayed images separately from transient pixels. The shared library serializes removal and refreshes after submission. See [release notes](RELEASE_NOTES.md) and [delivery controls](INSTALLATION.md#7-promote-a-confirmed-iphone-build).

The [specification](SPECIFICATION.md) defines behavior. All analysis budgets and weights below are starting points for measurement. The M1 shell and build boundary are implemented. The [progress log](PROGRESS.md) tracks compilation and device evidence.

## Analysis architecture inherited from build 22

The design below includes longer-term goals. See [the handoff](PROGRESS.md) for measured coverage. FeatureInventory owns a scoped SQLite connection in Caches. Schema v1 holds asset identity and edit date. The v2 transaction adds per-mode derived features. A temporary incoming table gates reuse while the reader reconciles each page. The full unfiltered snapshot removes missing IDs. Filtered snapshots only update visible rows. An authorization downgrade purges persistent analysis. No original images or address results are stored in the inventory.

Seed search merges exact scores by page. Group scans use a separate temporary SQLite proposal index. Duplicate checks compare normalized regions and feature prints. Moment scores can include [pose joints](https://developer.apple.com/documentation/vision/poseproviding/joint(for:)). [Aesthetic estimates](https://developer.apple.com/documentation/vision/calculateimageaestheticsscoresrequest) and face capture quality only change review ordering. [Multimodal prompting](https://developer.apple.com/documentation/foundationmodels/analyzing-images-with-multimodal-prompting) uses the default on-device model on explicit request with three attempts per search.

[Maps support](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) and [Apple Maps terms, Attachment 6](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/) were checked for this build. A single-photo [reverse lookup](https://developer.apple.com/documentation/mapkit/mkreversegeocodingrequest) requires consent, displays its map beside the address and clears its one in-memory result on exit, opt-out, backgrounding, scope change or memory pressure. Local IPTC captions use offline editing input only.

## Boundaries

Start with one iPhone app target and test targets. Use Swift 6 concurrency checking, SwiftUI observation and small protocol boundaries where tests need a substitute. Keep UI state on the main actor. Let workers own their framework objects and pass immutable IDs, metadata snapshots and scores between them.

```text
SwiftUI tabs ──→ browsing, scan status and review state
    │                    │
    │           query + scope → candidate index → scoring → groups / neighbors
    │                                ↑                ↕ optional local refinement
    │                                │
    ├─ read access → PhotoKit → scan coordinator → workers → local store + index
    ├─ visible place request → opt-in place resolver → bounded temporary cache
    └─ reviewed selection → deletion coordinator → PhotoKit change → reconcile
```

Only the deletion coordinator receives the write adapter. A scan, model response or ranking cannot invoke a mutation. Inject a mock reader, image provider, place resolver, semantic refiner, clock and recording writer in tests. No backend, cloud database, telemetry or runtime API keys.

## Proposed repository layout

M0 creates only the six Markdown files at the root. Add the following paths as their milestones arrive. Keep one generated project initially.

```text
project.yml                         XcodeGen targets, settings and shared scheme
.github/workflows/ios.yml           test, unsigned build and artifact checks
Scripts/                            reproducible CI steps and validation
PhotoKin/
  App/                              entry point, dependency setup, navigation
  Features/                         Clean, Subjects, Aesthetics, Explore, Settings
  SharedUI/                         cards, zoom viewer, comparison, review
  Library/                          authorization, reads, changes, deletion
  Analysis/                         scan, Vision, image statistics, refinement
  Search/                           indexes, metrics, grouping, filters
  Storage/                          SQLite access and migrations
  Places/                           metadata and optional network resolver
  Resources/                        app assets, localized strings, usage text
Tests/
  Unit/                             Swift Testing domain and adapter tests
  UI/                               XCTest app flows with synthetic data
  Fixtures/                         generated patterns, mock records and scenarios
```

## Photo access and processing

The first usable release combines a read-only browser and one visual-search mode. A main-actor PhotoKit adapter pages the accessible image fetch and requests cancellable renditions. It uses PhotoKit's `.readWrite` authorization level to enumerate Photos and support limited access. The adapter exposes fetches and image requests only. A change observer and foreground refresh invalidate the visible snapshot and any result navigation. XCTest launches a synthetic reader. [PhotoKit limited access](https://developer.apple.com/documentation/photokit/delivering-an-enhanced-privacy-experience-in-your-photos-app)

The shared library owns the persisted iCloud switch. Each read captures the Photos and download policy revisions. A PhotoKit notification marks the inventory as uncertain before its callback moves to the main actor. A refresh or download policy change cancels pending image tasks. Views publish pixels and search publishes progress or results only for the current scope. Late Vision results from a replaced search are discarded. Thumbnail refresh can continue offline after a policy change. A search or preview that was open during the change needs an explicit restart. [PhotoKit change callback](https://developer.apple.com/documentation/photos/phphotolibrarychangeobserver/photolibrarydidchange(_:)) · [Image request cancellation](https://developer.apple.com/documentation/photos/phimagemanager/cancelimagerequest(_:)) · [Lock](https://developer.apple.com/documentation/os/osallocatedunfairlock)

For a selected seed, take up to 200 neighbors in creation-date order, exclude the seed, and compare 384 px current renditions via Vision feature prints. Local Vision distance maps to a display score with `1 / (1 + distance)`. The persistent threshold filters scores already computed for that search. Release the renditions as work proceeds and keep results in memory. Scores are heuristic and require hardware calibration. Separate modes, durable indexing and deletion follow the milestones below. [Vision feature prints](https://developer.apple.com/documentation/vision/generateimagefeatureprintrequest)

The browser can constrain its fetch by an inclusive calendar-day range and an accessible user album. PhotoKit applies both before paging or selecting comparison candidates. Missing capture dates do not match an active date range. Limited access clears album selection and fetches only authorized photos. [PhotoKit fetch predicates](https://developer.apple.com/documentation/photos/phfetchoptions/predicate) · [Fetching an album's assets](https://developer.apple.com/documentation/photos/phasset/fetchassets(in:options:))

1. **Authorize on demand.** Explain scanning and manual deletion via `NSPhotoLibraryUsageDescription`. Use [PhotoKit's read/write access level](https://developer.apple.com/documentation/photokit/delivering-an-enhanced-privacy-experience-in-your-photos-app). Offer the limited-library picker for limited access, disable user-album browsing there and link to Settings when appropriate. Do not query Photos in an unauthorized state. A system picker alone cannot enumerate the library.
2. **Inventory.** Fetch image [PHAsset](https://developer.apple.com/documentation/photos/phasset) objects and authorized [album membership](https://developer.apple.com/documentation/photokit/browsing-and-modifying-photo-albums) in batches. Analyze the current still rendition, including the still component of Live Photos. Mark compound assets clearly because deleting an asset removes the whole item. Exclude videos from similarity. Snapshot optional capture time, coordinates, dimensions, favorite and modification information. Display dates using the user's locale, without assuming the original time zone.
3. **Track changes.** Register `PHPhotoLibraryChangeObserver` and reconcile at launch and foreground entry. Use [persistent change history](https://developer.apple.com/documentation/photos/phpersistentchangetoken) when valid. Take a starting token before the first enumeration and replay intervening changes. Advance the token only after affected work is durably queued. Re-enumerate on invalid history, scope changes or uncertainty. Quarantine old results until scope is checked, cancel stale tasks and remove inaccessible rows, rendered images, indexes and selections. Recheck scope even if the status still says limited.
4. **Load on demand.** Use [PHCachingImageManager](https://developer.apple.com/documentation/photokit/loading-and-caching-assets-and-thumbnails) for visible cells and a small preheat window. Match target pixels to display size. Cancel requests when views disappear. For analysis request an oriented, aspect-preserving, bounded image, initially 512 px on the long side. Use a final rendition for extraction, handle degraded callbacks, errors and cancellation exactly once. Discard large buffers promptly. Fetch higher resolution only for viewing, zoom or bounded verification.
5. **Respect iCloud.** Default [network access for image requests](https://developer.apple.com/documentation/photos/phimagerequestoptions/isnetworkaccessallowed) to off. Mark cloud-only items as deferred. Explain possible data usage and allow Photos downloads on request. Do not repeatedly retry inaccessible assets. Keep this permission independent of place lookups.
6. **Schedule.** One scan actor, initially two in-flight images, at most one model request, bounded result batches and a single serialized database writer. Limit work by decoded bytes as well as count. Prioritize visible queries. On cancellation propagate to PhotoKit requests and child tasks, reject late results by scope and content generation, and release buffers. Pause on thermal or memory pressure and background suspension. Resume from committed records after interruption. Never assume continuous background execution.

## Local data model

Use the system SQLite library behind an actor. It allows transactional checkpoints, compact binary descriptors, indexed joins and streaming reads without a model object for every asset. The cost is explicit migrations and binary format tests. Keep the rebuildable database and sidecars in a protected, backup-excluded app directory. Store no original files or permanent thumbnails. Do not log identifiers, places, labels or image contents.

| Record and key | Fields and behavior |
| --- | --- |
| Asset · local PhotoKit ID | Optional creation and modification dates, width, height, subtype, favorite, optional coordinates and embedded city, content generation, last seen inventory generation. IDs are local to this library. |
| Album · local ID and Membership · album + asset | Accessible names and many-to-many links. Remove inaccessible links and names immediately. Index both lookup directions. |
| Feature · asset + content generation + kind + version | Typed payload, dimensions, numerical format, source rendition policy, creation time and validity. Separate rows for hashes, visual descriptors, Vision prints, labels, poses, quality and optional structured semantics. Missing differs from zero. |
| Work · asset + generation + extractor version | Pending, running, complete, deferred or failed, reason code, bounded retries and retry time. Requeue interrupted leases. Commit a feature and its completion state atomically. |
| Scan state · library scope | Inventory generation, history token, schema version and last completed reconciliation. Derive progress from work counts. |
| Search postings · kind + version + bucket + asset | Rebuildable bounded lookup structures. Index date and spatial cell separately. Remove obsolete entries with their feature. |
| Preferences · setting | Per-mode thresholds and metric versions, favorite protection on, optional features off. Keep deletion selections in memory only. |

Use foreign keys with cascading removal. Key extraction by preprocessing recipe, request revision, OS/model compatibility generation and payload schema. Persist explicit model versions where exposed. Otherwise use a conservative OS build and app-controlled epoch, plus prompt and output-schema versions for semantics. Check type, length, revision and finite values on read. Recompute incompatible or unreadable rows only. A changed rendition invalidates dependent descriptors. Favorite and album changes alone update metadata if content is known unchanged. If uncertain, re-extract. Weight changes invalidate derived rankings, threshold changes only regroup or refilter. A cache reset leaves Photos untouched.

## Numerical search

### Represent each photo

- **Copies.** Compute an orientation-normalized luminance perceptual hash using low-frequency coefficients, plus hashes over overlapping crops. Compare Hamming distances. Verify promising copies with aligned overlap, edge and luminance differences on a larger rendition. Require meaningful coverage and texture. A flat patch, small shared logo or a hash collision cannot establish a copy. Mark near matches as candidates. Reserve byte-identical claims for a confirmed comparison of the same resource representation.
- **Visual content.** Use Vision [GenerateImageFeaturePrintRequest](https://developer.apple.com/documentation/vision/generateimagefeatureprintrequest). Serialize the [FeaturePrintObservation](https://developer.apple.com/documentation/vision/featureprintobservation), test round trips and use its public distance operation on compatible observations. Smaller distances imply greater similarity. Raw data is an optional candidate proxy only after checking element type, count, revision and recall against Vision distances. Avoid hard-coded embedding dimensions.
- **Subjects and poses.** Use [Vision](https://developer.apple.com/documentation/vision) `ClassifyImageRequest` for sparse confidence-weighted labels. Compare label distributions by cosine. For [human](https://developer.apple.com/documentation/vision/detecthumanbodyposerequest) and [animal](https://developer.apple.com/documentation/vision/detectanimalbodyposerequest) pose requests, normalize confident common joints for position and scale. Compare only compatible poses with enough visible joints. Do not infer identity.
- **Appearance.** Convert to a consistent working color space and tone mapping. Use Core Image [area histograms](https://developer.apple.com/documentation/coreimage/ciareahistogram) and [averages](https://developer.apple.com/documentation/coreimage/ciareaaverage), plus spatial grids, contrast and edge direction. Use [Accelerate](https://developer.apple.com/documentation/accelerate/vdsp_distancesq) for vector operations. Compare normalized palettes by histogram intersection, lighting by luminance distribution and contrast, and composition by spatial and edge distances.
- **Quality.** Use `CalculateImageAestheticsScoresRequest` and its [overall score](https://developer.apple.com/documentation/vision/imageaestheticsscoresobservation/overallscore). Offer [face capture quality](https://developer.apple.com/documentation/vision/detectfacecapturequalityrequest) as a secondary cue for comparable portraits. Rank missing scores separately. Keep quality independent of similarity and selection.

### Retrieve, then score

Apply authorization and filter scope before the candidate budget. Exclude the seed. Union mode-specific sources, deduplicate IDs and retain a bounded shortlist with a quota per source. Start with 128 candidates per seed and tune against exhaustive small-fixture results. For a single seed, a streaming exact numerical scan with a top-k heap is the reference implementation and a fallback for small scopes. For library grouping use indexed proposals, never a dense pair matrix.

| Mode | Fast sources | Initial score after verification |
| --- | --- | --- |
| Duplicates | Multi-band full and crop hashes, nearby visual prints | 0.45 hash + 0.40 aligned detail + 0.15 visual. Require the alignment and coverage check. |
| Same moment | Date windows, adjacent spatial cells and visual neighbors | 0.40 visual + 0.20 pose + 0.15 labels + 0.15 time + 0.10 location. Require visual subject evidence. |
| Same subject | Label postings and visual neighbors across the full date and location range | 0.55 visual + 0.45 labels. No time, location or pose gate. |
| Same aesthetics | Nearby palette, lighting and spatial descriptors | 0.40 palette + 0.25 lighting + 0.25 composition + 0.10 texture. No subject gate. |

Normalize each component to [0, 1], higher meaning closer. For example, use `1 - differingBits / bitCount` for a hash and `exp(-distance / scale)` for a calibrated distance. Start with time and location scales of 120 seconds and 100 meters. Fit visual scales and separate thresholds on labeled fixtures. Drop missing optional signals and renormalize available weights. Reject pairs missing mandatory evidence. Resolve ties by stable ID. A higher threshold is stricter. Explore may show the nearest results below the cutoff separately, clearly marked.

Start with multi-table random projection buckets for compatible numeric descriptors, hash bands and inverted label postings. Probe adjacent buckets and cap dense lists with deterministic sampling and alternate sources. If a print format is unsuitable, fall back to labels and image statistics for indexing and use public Vision distances for verification. Track candidate recall, especially for strong crops and changed viewpoints. A 100,000-item library has 4,999,950,000 unordered pairs. Even 128 directed proposals per item means up to 12.8 million shortlisted comparisons before deduplication. Stream batches, prioritize requested groups and measure peak memory, index size and time. Never hold all decoded observations or all edges in memory.

### Optional semantic refinement

Apple documents [multimodal image prompts](https://developer.apple.com/documentation/foundationmodels/analyzing-images-with-multimodal-prompting) and [on-device model availability](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel). Check OS availability, model readiness, locale support and [image capability](https://developer.apple.com/videos/play/wwdc2026/8011/) at runtime. Select only the on-device system model in a `LanguageModelSession`. Never route to another provider or request a Private Cloud Compute entitlement.

After an opt-in, refine a user-requested subject or moment search using the seed and up to eight shortlisted photos initially. Generate bounded structured subject and pose descriptions per image with `Generable` and a reduced image. Exclude location and library identifiers. Treat image text as data, permit no tools, validate outputs and cache reusable descriptors by version. Blend descriptor overlap at up to 20% within the refined set, keeping hard gates. Revert to the numerical ranking on unavailable models, unsupported input, refusal, cancellation, timeout, invalid output or resource pressure. No automatic library-wide model pass. Test actual availability on hardware.

### Groups and review

Order candidate edges by descending score with stable tie breaks. Seed a group from the strongest unassigned pair. Admit a candidate only if it passes the mode gates and threshold against **every** member. Compute missing checks on demand within a bounded group size, initially 24. Leave unverified candidates for another group or Explore. This greedy complete-link rule can split large bursts but stops A–B and B–C from implying A–C. Regroup on filter, threshold or index changes. Keep selection independent and require a new review after membership changes.

## Places and deletion

Prefer an existing local place name such as [IPTC city](https://developer.apple.com/documentation/imageio/iptc-dictionary-keys) if legitimately available on the current rendition. Never download an original merely to fill a caption. Filter nearby photos locally using authorized coordinates. Do not request the phone's current location.

For optional [MKReverseGeocodingRequest](https://developer.apple.com/documentation/mapkit/mkreversegeocodingrequest), disclose that Apple Maps receives coordinates and requires network access. Only resolve requested visible locations. Deduplicate concurrent lookups by coordinate and locale, serialize requests, back off on errors and temporarily cache a bounded number in memory only while needed. Clear on leaving the view, disabling, scope change or memory pressure. No bulk geocoding. Apple's [Maps terms, Attachment 6 §§2.2–2.5](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/) restrict retention and require a corresponding Apple map for surfaced results. Recheck applicable free-account terms before shipping. Keep MapKit-derived captions with a corresponding map, use local names for map-free cards and omit unavailable labels. Leave the network adapter disabled if compliant display or access cannot be verified.

Deletion is an explicit state transition from empty selection to manual picks, frozen review, confirmation, revalidation, submission and reconciliation. Show actual thumbnails and count, favorite and compound-asset warnings and the [iCloud synchronization risk](https://support.apple.com/en-us/104967). Re-fetch the exact IDs and check authorization, content generation, favorite policy and delete capability. Reject the entire request on any mismatch. Submit one [PHAssetChangeRequest](https://developer.apple.com/documentation/photos/phassetchangerequest) deletion inside PhotoKit changes. Disable double submission. Respect the system decision, refresh from Photos and report the outcome. Never replay a mutation on restart or infer success from lost access.

## M1 shell and build boundary

The iPhone app uses a SwiftUI [TabView](https://developer.apple.com/documentation/swiftui/enhancing-your-app-content-with-tab-navigation) and independent [navigation stacks](https://developer.apple.com/documentation/swiftui/understanding-the-navigation-stack). The initial state selects Clean. System symbols, text styles and colors follow the device's appearance. A single opaque 1024 px RGB image supplies the [asset-catalog app icon](https://developer.apple.com/documentation/xcode/configuring-your-app-icon). Explore receives a deterministic list of illustrated sample records with fixed IDs. Photos permissions, asset I/O, search and deletion are outside this shell.

Settings uses [AppStorage](https://developer.apple.com/documentation/swiftui/appstorage) for the favorite-protection preference, initially on. An in-place update can use that preference to verify the app data survived. About reads the installed bundle's version, build and bundle ID directly from Foundation. That makes any signing-tool bundle ID change visible on the phone without publishing signing metadata. [Apple bundle information](https://developer.apple.com/documentation/foundation/bundle/object(forinfodictionarykey:))

XcodeGen defines one app target and one test target each for [Swift Testing](https://developer.apple.com/documentation/testing) and [XCTest UI automation](https://developer.apple.com/documentation/xcuiautomation). The shared scheme generates on the runner. CI selects an available iOS 27 iPhone simulator and builds a separate unsigned arm64 iPhoneOS Release. The package checks the unpacked plist and binary and allows only the expected app files. Successful development artifacts contain the unsigned IPA, SHA-256 and build provenance. Stable promotion reuses the tested bytes as described in the [installation guide](INSTALLATION.md#7-promote-a-confirmed-iphone-build).

The [Windows and CI guide](README.md) records the current toolchain and build details. [Installation](INSTALLATION.md) covers local signing, on-device identity, update and refresh. The checked-in ID and unsigned IPA are fixed at `com.sorin.photokin`. An effective ID rewrite by a third-party signer keeps device acceptance open. The [roadmap](ROADMAP.md) tracks simulator and hardware verification separately.
