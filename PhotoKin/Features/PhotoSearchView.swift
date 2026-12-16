import SwiftUI
import UIKit

struct PhotoSearchView: View {
    let library: PhotoLibrary
    let seed: LibraryPhoto

    @AppStorage("visualSimilarityThreshold") private var threshold = 0.45
    @AppStorage("momentSimilarityThreshold") private var momentThreshold = 0.45
    @AppStorage("subjectSimilarityThreshold") private var subjectThreshold = 0.45
    @AppStorage("appearanceSimilarityThreshold") private var appearanceThreshold = 0.7
    @Environment(\.scenePhase) private var phase
    @State private var mode: SearchMode
    @State private var request: PhotoSearchRequest?
    @State private var search = PhotoSearch()
    @State private var review = MatchReview()
    @State private var byQuality = false
    @State private var useAdvice = false
    @State private var assessment: Task<Void, Never>?
    @State private var initialRevision: Int

    init(library: PhotoLibrary, seed: LibraryPhoto, initialMode: SearchMode = .visual) {
        self.library = library
        self.seed = seed
        _mode = State(initialValue: initialMode)
        _request = State(initialValue: PhotoSearchRequest(scope: library.scope, mode: initialMode))
        _initialRevision = State(initialValue: library.revision)
    }

    private var currentThreshold: Binding<Double> {
        switch mode {
        case .visual: $threshold
        case .moment: $momentThreshold
        case .subject: $subjectThreshold
        case .appearance: $appearanceThreshold
        }
    }

    var body: some View {
        let scope = library.scope
        let activeRequest = request?.scope == scope ? request : nil
        Group {
            if initialRevision == scope.revision {
                searchList(in: scope)
            } else {
                ContentUnavailableView("Photos changed", systemImage: "photo")
            }
        }
        .navigationTitle("Similar Photos")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: activeRequest) {
            guard let activeRequest, search.request != activeRequest else { return }
            assessment?.cancel()
            assessment = nil
            useAdvice = false
            review = MatchReview()
            byQuality = false
            await search.run(activeRequest, seed: seed, library: library) { image in
                try? await SearchModes.feature(for: image, mode: activeRequest.mode)
            } score: { reference, comparison in
                SearchModes.similarity(reference, comparison)
            }
        }
        .onDisappear { assessment?.cancel() }
        .onChange(of: phase) {
            if phase == .background {
                assessment?.cancel()
                if search.phase == .searching { request = nil }
            }
        }
        .onChange(of: library.scope) { assessment?.cancel() }
        .onChange(of: mode) { _, selectedMode in
            request = PhotoSearchRequest(scope: library.scope, mode: selectedMode)
        }
    }

    private func searchList(in scope: PhotoReadScope) -> some View {
        List {
            Section {
                Picker("Mode", selection: $mode) {
                    ForEach(SearchMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                }
                .pickerStyle(.segmented)
                NavigationLink {
                    PhotoPreview(library: library, photo: seed)
                } label: {
                    photoRow(seed, title: "Selected photo")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Similarity")
                        .font(.headline)
                    Slider(value: currentThreshold, in: 0...1, step: 0.05) {
                        Text("Minimum similarity")
                    } minimumValueLabel: {
                        Text("Broader").font(.caption)
                    } maximumValueLabel: {
                        Text("Stricter").font(.caption)
                    }
                    .accessibilityValue(currentThreshold.wrappedValue.formatted(.percent))
                    Text("Minimum score \(currentThreshold.wrappedValue.formatted(.percent))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Compares all accessible photos in the current filters and shows up to \(PhotoSearch.resultLimit) highest scores. Scores indicate relative similarity. Subject compares labels. Moment can include one person’s pose. Appearance compares palette and layout.")
            }

            Section("Matches") {
                if search.request?.scope == scope && search.request?.mode == mode &&
                    (request == nil || search.request == request) {
                    let ranked = VisualSimilarity.ranked(search.matches, threshold: currentThreshold.wrappedValue)
                    searchStatus(scope: scope, hasMatches: !ranked.isEmpty)
                    if search.incompatibleCount > 0 {
                        Text("\(search.incompatibleCount) pairs lacked compatible Moment evidence.")
                    }
                    if search.cloudCount > 0 {
                        Text("\(search.cloudCount) photos require iCloud downloads.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if search.unavailableCount > 0 {
                        Text("\(search.unavailableCount) photos could not be analyzed.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if search.phase == .finished, !ranked.isEmpty, let request {
                        reviewControls(ranked, request: request)
                    }
                    ForEach(byQuality || useAdvice ? review.ordered(ranked, byQuality: byQuality) : ranked) { match in
                        NavigationLink {
                            PhotoPreview(library: library, photo: match.photo, comparison: seed)
                        } label: {
                            photoRow(match.photo, title: "Match score \(VisualSimilarity.displayedScore(match.score).formatted(.percent.precision(.fractionLength(1))))")
                        }
                        .accessibilityIdentifier(match.photo.title.map { "similar-photo-result-\($0)" } ?? "similar-photo-result")
                    }
                } else if request?.scope == scope {
                    ProgressView()
                } else {
                    Text("iCloud download settings changed.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    searchButton(in: scope)
                }
            }
        }
    }

    @ViewBuilder
    private func searchStatus(scope: PhotoReadScope, hasMatches: Bool) -> some View {
        switch search.phase {
        case .searching:
            ProgressView(
                "Compared \(search.completedCount) of \(search.candidateCount)",
                value: Double(search.completedCount),
                total: Double(max(search.candidateCount, 1))
            )
            Button("Cancel search") {
                search.stop()
                request = nil
            }
        case .finished:
            if !hasMatches {
                Text("No matches at this threshold. Try moving the slider toward Broader.")
                    .foregroundStyle(.secondary)
            }
        case .stopped:
            Text("Search stopped. Matches found so far are shown below.").foregroundStyle(.secondary)
            searchButton(in: scope)
        case .empty:
            Text("Share at least one other photo to compare.").foregroundStyle(.secondary)
        case .seedInCloud:
            Text("The selected photo requires iCloud downloads.").foregroundStyle(.secondary)
        case .seedUnavailable:
            Text("The selected photo could not be analyzed.").foregroundStyle(.secondary)
            searchButton(in: scope)
        }
    }

    @ViewBuilder
    private func reviewControls(_ ranked: [PhotoMatch], request: PhotoSearchRequest) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if review.busy {
                ProgressView("Reviewing on this iPhone")
                Button("Cancel review") { assessment?.cancel(); assessment = nil }
            } else {
                Button("Estimate quality for top 12") { assess(ranked, request: request, semantic: false) }
                if !review.quality.isEmpty {
                    Toggle("Order by estimated quality", isOn: $byQuality)
                }
                if mode == .moment || mode == .subject {
                    if review.model.available {
                        Button("Compare top 3 with Apple Intelligence on this iPhone") {
                            byQuality = false
                            assess(ranked, request: request, semantic: true)
                        }
                        .disabled(review.attempted.count >= 3)
                    } else {
                        Text("On-device image model unavailable. Numerical results are shown.").font(.caption)
                    }
                }
            }
            Text(byQuality ? "Order by quality" : useAdvice ? "On-device advice for top three" : "Order by similarity")
            if !review.answers.isEmpty {
                Toggle("Apply on-device ordering", isOn: $useAdvice).disabled(byQuality)
            }
            if !review.message.isEmpty { Text(review.message).font(.caption) }
        }
        .buttonStyle(.borderless)
    }

    private func assess(_ ranked: [PhotoMatch], request: PhotoSearchRequest, semantic: Bool) {
        let owner = review
        assessment?.cancel()
        assessment = Task {
            await owner.assess(ranked, request: request, seed: seed, library: library, semantic: semantic)
            guard !Task.isCancelled, self.request == request, library.isCurrent(request.scope) else { return }
            byQuality = !semantic && !owner.quality.isEmpty
            useAdvice = semantic && !owner.answers.isEmpty
            assessment = nil
        }
    }

    private func searchButton(in scope: PhotoReadScope) -> some View {
        Button("Search again") { request = PhotoSearchRequest(scope: scope, mode: mode) }
    }

    private func photoRow(_ photo: LibraryPhoto, title: String) -> some View {
        HStack(spacing: 12) {
            PhotoThumbnail(library: library, photo: photo)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                PlaceCaption(library: library, photo: photo)
                if let score = review.quality[photo.id] {
                    Text("Estimated quality \(score.formatted(.percent))").font(.caption)
                }
                if let same = review.answers[photo.id] {
                    Text(same ? "Model suggests a match" : "Model suggests a difference").font(.caption)
                }
                if let date = photo.date {
                    Text(date, format: .dateTime.year().month(.abbreviated).day().hour().minute())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if photo.isFavorite {
                    Label("Favorite", systemImage: "heart.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct PhotoPreview: View {
    let library: PhotoLibrary
    let photo: LibraryPhoto
    let comparison: LibraryPhoto?
    @State private var requestedScope: PhotoReadScope
    @State private var originGeneration: Int
    @State private var initialRevision: Int
    @State private var loaded: (scope: PhotoReadScope, result: PhotoImageResult)?
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var zoomGesture: CGFloat = 1
    @GestureState private var dragGesture: CGSize = .zero

    init(library: PhotoLibrary, photo: LibraryPhoto, comparison: LibraryPhoto? = nil) {
        self.library = library
        self.photo = photo
        self.comparison = comparison
        _originGeneration = State(initialValue: library.reviewGeneration)
        _requestedScope = State(initialValue: library.scope)
        _initialRevision = State(initialValue: library.revision)
    }

    var body: some View {
        let scope = library.scope
        let activeScope = requestedScope == scope && initialRevision == scope.revision ? scope : nil
        Group {
            if requestedScope != scope || scope.revision != initialRevision {
                ContentUnavailableView("Photos changed", systemImage: "photo")
            } else if let loaded, loaded.scope == scope {
                preview(loaded.result)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Photo")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if activeScope != nil, let latitude = photo.latitude, let longitude = photo.longitude {
                NavigationLink {
                    PhotoPlaceView(library: library, source: photo, scope: scope, latitude: latitude, longitude: longitude)
                } label: { Label("Photo location", systemImage: "mappin.circle") }
            }
            if activeScope != nil, originGeneration == library.reviewGeneration, let comparison {
                NavigationLink("Compare") {
                    PhotoComparison(library: library, original: requestedScope, generation: originGeneration, first: comparison, second: photo)
                }
                NavigationLink("Review removal") {
                    PhotoRemovalReview(library: library, scope: scope, photos: [photo], single: true)
                }
                .accessibilityIdentifier("review-match")
            }
        }
        .task(id: activeScope) {
            guard let activeScope else { return }
            let result = await library.image(for: photo, size: 1600, fit: true, in: activeScope)
            if !Task.isCancelled, library.isCurrent(activeScope) {
                loaded = (activeScope, result)
            }
        }
    }

    @ViewBuilder
    private func preview(_ result: PhotoImageResult) -> some View {
        switch result {
        case let .image(image):
            GeometryReader { geometry in
                let scale = min(5, max(1, zoom * zoomGesture))
                let fit = min(geometry.size.width / max(1, image.size.width), geometry.size.height / max(1, image.size.height))
                let limitX = max(0, (image.size.width * fit * scale - geometry.size.width) / 2)
                let limitY = max(0, (image.size.height * fit * scale - geometry.size.height) / 2)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .scaleEffect(scale)
                    .offset(x: min(limitX, max(-limitX, offset.width + dragGesture.width)),
                            y: min(limitY, max(-limitY, offset.height + dragGesture.height)))
                    .gesture(
                        MagnifyGesture()
                            .updating($zoomGesture) { value, state, _ in state = value.magnification }
                            .onEnded { value in
                                zoom = min(5, max(1, zoom * value.magnification))
                                if zoom == 1 { offset = .zero }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .updating($dragGesture) { value, state, _ in
                                if zoom > 1 { state = value.translation }
                            }
                            .onEnded { value in
                                let maxX = geometry.size.width * (zoom - 1) / 2
                                let maxY = geometry.size.height * (zoom - 1) / 2
                                offset = CGSize(
                                    width: min(maxX, max(-maxX, offset.width + value.translation.width)),
                                    height: min(maxY, max(-maxY, offset.height + value.translation.height))
                                )
                            }
                    )
                    .onTapGesture(count: 2) {
                        zoom = zoom == 1 ? 2 : 1
                        offset = .zero
                    }
                    .accessibilityLabel("Photo preview")
                    .accessibilityValue("Zoom \(Int(zoom * 100)) percent")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: zoom = min(5, zoom + 1)
                        case .decrement:
                            zoom = max(1, zoom - 1)
                            if zoom == 1 { offset = .zero }
                        @unknown default: break
                        }
                    }
            }
            .clipped()
        case .cloudUnavailable:
            ContentUnavailableView("Preview requires iCloud downloads", systemImage: "icloud")
        case .unavailable, .invalidated, .cancelled:
            ContentUnavailableView("Preview unavailable", systemImage: "photo")
        }
    }
}

private struct ReviewImage: View {
    let library: PhotoLibrary
    let scope: PhotoReadScope
    let photo: LibraryPhoto
    let ready: () -> Void
    @State private var image: UIImage?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .onAppear(perform: ready)
            } else if failed {
                Button("Image unavailable · Retry") { attempt += 1 }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 160, maxHeight: 320)
        .task(id: attempt) {
            failed = false
            let result = await library.image(for: photo, size: 800, fit: true, in: scope)
            guard !Task.isCancelled, library.isCurrent(scope) else { return }
            if case let .image(pixels) = result { image = pixels }
            else { failed = true }
        }
        .onDisappear { image = nil }
    }
}

struct PhotoRemovalReview: View {
    let library: PhotoLibrary
    let scope: PhotoReadScope
    let photos: [LibraryPhoto]
    @AppStorage("protectFavorites") private var protectFavorites = true
    @State private var generation: Int
    @State private var frozenScope: PhotoReadScope
    @State private var original: [LibraryPhoto]
    @State private var selected: Set<String>
    @State private var seen: Set<String> = []
    @State private var confirming = false
    @State private var deletion = PhotoDeletion()

    init(library: PhotoLibrary, scope: PhotoReadScope, photos: [LibraryPhoto], single: Bool = false) {
        self.library = library
        self.scope = scope
        self.photos = photos
        _original = State(initialValue: photos)
        _frozenScope = State(initialValue: scope)
        _generation = State(initialValue: library.reviewGeneration)
        _selected = State(initialValue: single ? [] : Set(photos.map(\.id)))
    }

    private var valid: Bool {
        frozenScope == scope && scope == library.scope && generation == library.reviewGeneration &&
            photos == original && !library.submitting && deletion.state == .ready
    }

    private var batch: [LibraryPhoto] { original.filter { selected.contains($0.id) } }

    private var canSubmit: Bool {
        valid && PhotoDeletionValidation.ready(original, selected: selected, seen: seen, protectFavorites: protectFavorites)
    }

    var body: some View {
        List {
            if valid {
                ForEach(Array(original.enumerated()), id: \.element.id) { index, photo in
                    Section("Item \(index + 1) of \(original.count)") {
                        ReviewImage(library: library, scope: scope, photo: photo) { seen.insert(photo.id) }
                        NavigationLink("Inspect photo") { PhotoPreview(library: library, photo: photo) }
                        Text(photo.isFavorite ? "Favorite" : "Not a favorite")
                        if photo.live { Text("Includes Live Photo motion and audio.") }
                        if photo.burst { Text("Burst item. Check the burst in Photos.") }
                        Toggle("Select for removal", isOn: Binding(
                            get: { selected.contains(photo.id) },
                            set: { include in
                                confirming = false
                                if include { selected.insert(photo.id) }
                                else { selected.remove(photo.id) }
                            }
                        ))
                        .disabled(photo.modificationDate == nil || (protectFavorites && photo.isFavorite))
                    }
                }
                Text("Inspect each selected image. Removal can affect iCloud, other devices and Shared Library participants.")
                Button("Delete selected (\(selected.count))", role: .destructive) { confirming = true }
                    .disabled(!canSubmit)
            } else {
                Text("Review closed. Check the library and start a fresh review.")
            }
        }
        .navigationTitle("Review removal")
        .onChange(of: canSubmit) { if !canSubmit { confirming = false } }
        .confirmationDialog("Delete \(selected.count) selected items?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Delete selected (\(selected.count))", role: .destructive) {
                let approved = batch
                Task {
                    guard canSubmit, batch == approved else { return }
                    await deletion.confirm(approved, scope: scope, library: library, protectFavorites: protectFavorites)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This may also delete these items from iCloud and your other devices.")
        }
    }
}

private struct PhotoComparison: View {
    let library: PhotoLibrary
    let original: PhotoReadScope
    let generation: Int
    let first: LibraryPhoto
    let second: LibraryPhoto

    var body: some View {
        if original != library.scope || generation != library.reviewGeneration {
            Text("Photos changed. Return to the library.")
        } else {
            HStack(spacing: 8) {
                VStack {
                    Text("Seed").font(.caption)
                    PhotoPreview(library: library, photo: first)
                        .accessibilityLabel("Seed photo")
                    NavigationLink("Review removal") {
                        PhotoRemovalReview(library: library, scope: original, photos: [first], single: true)
                    }
                }
                VStack {
                    Text("Match").font(.caption)
                    PhotoPreview(library: library, photo: second)
                        .accessibilityLabel("Match photo")
                    NavigationLink("Review removal") {
                        PhotoRemovalReview(library: library, scope: original, photos: [second], single: true)
                    }
                }
            }
            .padding(.horizontal)
            .navigationTitle("Compare")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
