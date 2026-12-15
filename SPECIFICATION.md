# PhotoKin requirements

PhotoKin helps someone explore their iPhone photo library, compare similar photos, organize the results and decide which photos to remove. The owner makes every removal decision. These are product requirements across milestones. [PROGRESS.md](PROGRESS.md) records what exists today.

## Platform and delivery

- **P1** Develop on Windows 11 using Codex and a public GitHub repository. No local Mac or Xcode is required. Use native Swift, SwiftUI, XcodeGen, iOS 27.0 as the deployment floor and iPhone 18 Pro as the primary performance and layout target.
- **P2** Keep the app bundle identifier `com.sorin.photokin`. Compile and run automated tests on a GitHub Actions macOS runner with Xcode 27. Produce unsigned device IPAs for personal signing and installation with Sideloadly on Windows and a free Apple Account. No functionality may require paid program membership.
- **P3** Check current official Apple developer documentation before implementing APIs. Prefer PhotoKit, Vision, Foundation Models, Core Image, Accelerate, local persistence such as SwiftData or SQLite, and optional MapKit. Check OS, device and model availability and provide usable fallbacks.

## Search and organization

| ID | Mode | A successful match | What to guard against |
| --- | --- | --- | --- |
| S1 | Duplicates | Identical or near-identical images, including resized, cropped, recompressed and lightly edited copies | Adjacent burst frames with distinct expressions or details |
| S2 | Same moment | The same subject in similar poses, especially photos close in time or location | Unrelated subjects shot seconds apart or in one venue |
| S3 | Same subject | Semantically similar subjects across viewpoint, background, place and date | Shared scenery or colors alone |
| S4 | Same aesthetics | Similar color, lighting, atmosphere, composition or overall appearance, even across different subjects | Merely having a similar quality score |

- **S5** Any accessible photograph can be the query in any mode. Return ranked nearest neighbors excluding the query. Explain pending analysis, unavailable content, limited scope, no matches and partial results. Provide independent, configurable metrics and adjustable thresholds. Recompute groups when criteria change. Prevent chains from joining unrelated endpoints.
- **S6** Filter by date range, accessible album and location, including combinations. Treat unknown values explicitly. Use groups, filters and ranking for organization. Changes to group membership must leave Photos untouched.
- **S7** Use fast numerical retrieval first. Optionally refine a bounded shortlist with multimodal analysis by the on-device Apple Intelligence model. Every mode works with the numerical path alone. Never run foundation model inference over all pairs.
- **S8** Handle large libraries with incremental scans, cancellation, progress, resume after interruption, bounded parallelism, memory-efficient thumbnails and durable versioned feature caching. Invalidate outdated features on edits, incompatible model or extraction changes and loss of access. Avoid re-extracting pixels for a threshold change.

## Interface

Use a minimalist native interface. **U1** The initial main screen and the Settings → About section must each visibly display the exact inscription `Inspired by Nicu`, including before Photos access is granted.

| ID | Tab | Primary controls and content |
| --- | --- | --- |
| U2 | Clean | Main screen. Switch between Duplicates and Same moment, inspect groups and review manual selections. |
| U3 | Subjects | Browse Same subject groups and adjust similarity. |
| U4 | Aesthetics | Browse Same aesthetics groups and adjust similarity. |
| U5 | Explore | Choose any accessible seed, switch among all four modes and inspect ranked neighbors. |
| U6 | Settings | Permissions, scan controls and status, favorite protection, optional services, cache management and About. |

- **U7** Show available capture date, time and a compact place name below each photograph. Show favorite status. Omit unavailable fields or identify them as unknown. Do not invent dates, times, locations, quality scores or other metadata.
- **U8** Support full-screen viewing, zoom, side-by-side comparison, aesthetic quality ranking, manual selection and batch deletion. Quality can guide review but cannot select photos. Keep selection distinct from the image used for search. Support legible text, accessible controls and clear selected states.

## Access, removal and privacy

- **D1** Explain access at the point of use. With limited authorization scan only the chosen assets and offer to manage the selection. Explain that only full access covers the entire available library and allows user-album browsing. Handle denial, restrictions, revocation and changes without exposing stale content.
- **D2** Never automatically delete. Start with an empty selection. Protect favorites from inadvertent selection by default. Require explicit selection, review of the exact set and count, a clear warning that deletion may sync across iCloud devices, and affirmative confirmation before requesting authorized deletion through PhotoKit. Honor the system prompt and its outcome. Cancellation, changed assets and failures must never trigger automatic retries.
- **D3** Never upload photos or photo metadata to GitHub or external AI services. No runtime OpenAI APIs or other external AI inference. Private Cloud Compute requires explicit user authorization and is excluded from the planned app. Keep analysis and derived data local. Clearly distinguish optional iCloud Photos downloads from inference.
- **D4** Reverse geocoding is optional, cached, off by default and identified as network-dependent. Explain which location data may leave the phone before opt-in. Honor provider restrictions, handle offline use and allow disabling and clearing the cache. Local location filtering must work without network lookup.

## Development and acceptance

- **T1** Provide mock libraries, deterministic synthetic images and metadata, controllable failure cases and fake services for automated tests. No personal photographs in the repository. No live library changes, real credentials or online inference in CI.
- **T2** Deliver small independently testable milestones, preferably installable. Run appropriate tests, validate compilation through Actions when a build target exists, preserve past behavior and update the documentation before closing each milestone. Report changes, open issues and unverified checks. Keep the six root documents current and avoid unnecessary architectural rewrites.
- **T3** M0 is research and documentation only. The first implementation and compilation gate is M1. See [ROADMAP.md](ROADMAP.md) for acceptance examples and [README.md](README.md) for the Windows workflow.
