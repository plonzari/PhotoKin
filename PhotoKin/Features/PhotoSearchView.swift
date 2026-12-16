import SwiftUI
import UIKit

struct PhotoSearchView: View {
    let library: PhotoLibrary
    let seed: LibraryPhoto

    @AppStorage("visualSimilarityThreshold") private var threshold = 0.45
    @AppStorage("momentSimilarityThreshold") private var momentThreshold = 0.45
    @AppStorage("subjectSimilarityThreshold") private var subjectThreshold = 0.45
    @AppStorage("appearanceSimilarityThreshold") private var appearanceThreshold = 0.7
    @State private var mode: SearchMode
    @State private var request: PhotoSearchRequest?
    @State private var search = PhotoSearch()
    @State private var review = MatchReview()
    @State private var byQuality = false
    @State private var assessment: Bool?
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
            assessment = nil
            review = MatchReview()
            byQuality = false
            await search.run(activeRequest, seed: seed, library: library) { image in
                try? await SearchModes.feature(for: image, mode: activeRequest.mode)
            } score: { reference, comparison in
                SearchModes.similarity(reference, comparison)
            }
        }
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
                Text("Compares all accessible photos in the current filters and shows up to \(PhotoSearch.resultLimit) highest scores. Scores indicate relative similarity.")
            }

            Section("Matches") {
                if search.request?.scope == scope && search.request?.mode == mode &&
                    (request == nil || search.request == request) {
                    let ranked = VisualSimilarity.ranked(search.matches, threshold: currentThreshold.wrappedValue)
                    searchStatus(scope: scope, hasMatches: !ranked.isEmpty)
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
                    ForEach(review.ordered(ranked, byQuality: byQuality)) { match in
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
                Button("Cancel review") { assessment = nil }
            } else {
                Button("Estimate quality for top 12") { assessment = false }
                if !review.quality.isEmpty {
                    Toggle("Order by estimated quality", isOn: $byQuality)
                }
                if mode == .moment || mode == .subject {
                    if review.model.available {
                        Button("Compare top 3 with Apple Intelligence on this iPhone") {
                            byQuality = false
                            assessment = true
                        }
                        .disabled(review.attempted.count >= 3)
                    } else {
                        Text("On-device image model unavailable. Numerical results are shown.").font(.caption)
                    }
                }
            }
            if !review.message.isEmpty { Text(review.message).font(.caption) }
        }
        .buttonStyle(.borderless)
        .task(id: assessment) {
            guard let semantic = assessment else { return }
            await review.assess(ranked, request: request, seed: seed, library: library, semantic: semantic)
            if !Task.isCancelled {
                byQuality = !semantic
                assessment = nil
            }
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

private struct PhotoPreview: View {
    let library: PhotoLibrary
    let photo: LibraryPhoto
    let comparison: LibraryPhoto?
    @State private var requestedScope: PhotoReadScope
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
        _requestedScope = State(initialValue: library.scope)
        _initialRevision = State(initialValue: library.revision)
    }

    var body: some View {
        let scope = library.scope
        let activeScope = requestedScope == scope && initialRevision == scope.revision ? scope : nil
        Group {
            if scope.revision != initialRevision {
                ContentUnavailableView("Photos changed", systemImage: "photo")
            } else if activeScope == nil {
                Button("Load preview") { requestedScope = scope }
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
                    PhotoPlaceView(library: library, scope: scope, latitude: latitude, longitude: longitude)
                } label: { Label("Photo location", systemImage: "mappin.circle") }
            }
            if activeScope != nil, let comparison {
                NavigationLink("Compare") {
                    PhotoComparison(library: library, first: comparison, second: photo)
                }
                NavigationLink("Review removal") {
                    PhotoRemovalReview(library: library, photo: photo)
                }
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
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .scaleEffect(scale)
                    .offset(x: offset.width + dragGesture.width, y: offset.height + dragGesture.height)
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

struct PhotoRemovalReview: View {
    let library: PhotoLibrary
    @State private var photos: [LibraryPhoto]
    @AppStorage("protectFavorites") private var protectFavorites = true
    @State private var deletion = PhotoDeletion()
    @State private var confirming = false
    @State private var reviewedScope: PhotoReadScope

    init(library: PhotoLibrary, photo: LibraryPhoto) {
        self.init(library: library, photos: [photo])
    }

    init(library: PhotoLibrary, photos: [LibraryPhoto]) {
        self.library = library
        _photos = State(initialValue: photos)
        _reviewedScope = State(initialValue: library.scope)
    }

    var body: some View {
        List {
            if library.scope == reviewedScope && deletion.state != .deleted {
                Section("Selected for removal (\(photos.count))") {
                    ForEach(photos) { photo in
                        HStack {
                            PhotoThumbnail(library: library, photo: photo)
                                .frame(width: 100, height: 100)
                            VStack(alignment: .leading) {
                                PlaceCaption(library: library, photo: photo)
                                if let date = photo.date {
                                    Text(date, format: .dateTime.year().month().day().hour().minute())
                                }
                                if photo.isFavorite {
                                    Label("Favorite", systemImage: "heart.fill")
                                }
                            }
                        }
                    }
                    Text("Deleting these items can remove them from iCloud Photos and your other devices. Live Photos and burst items may contain more than one component.")
                        .font(.footnote)
                    if protectFavorites && photos.contains(where: \.isFavorite) {
                        Text("Favorites are protected in Settings.")
                            .foregroundStyle(.secondary)
                    }
                    if photos.contains(where: { $0.modificationDate == nil }) {
                        Text("One or more items cannot be verified for removal.")
                            .foregroundStyle(.secondary)
                    }
                    Button("Delete selected (\(photos.count))", role: .destructive) { confirming = true }
                        .disabled(photos.isEmpty || deletion.state != .ready || (protectFavorites && photos.contains(where: \.isFavorite)) || photos.contains(where: { $0.modificationDate == nil }))
                }
            }
            switch deletion.state {
            case .submitting: ProgressView("Requesting deletion")
            case .deleted: Text("Selection deleted.")
            case .failed: Text("Selection was not deleted. Return to the library and review it again.")
            case .ready:
                if library.scope != reviewedScope {
                    Text("Photos access or the library changed. Return and review the photo again.")
                }
            }
        }
        .navigationTitle("Review removal")
        .confirmationDialog("Delete \(photos.count) selected items?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Delete selected (\(photos.count))", role: .destructive) {
                Task {
                    await deletion.confirm(photos, scope: reviewedScope, library: library, protectFavorites: protectFavorites)
                }
            }
        } message: {
            Text("This may also delete these items from iCloud and your other devices.")
        }
    }
}

private struct PhotoComparison: View {
    let library: PhotoLibrary
    let first: LibraryPhoto
    let second: LibraryPhoto

    var body: some View {
        HStack(spacing: 8) {
            VStack {
                Text("Selected").font(.caption)
                PhotoPreview(library: library, photo: first)
                NavigationLink("Review removal") {
                    PhotoRemovalReview(library: library, photo: first)
                }
            }
            VStack {
                Text("Match").font(.caption)
                PhotoPreview(library: library, photo: second)
                NavigationLink("Review removal") {
                    PhotoRemovalReview(library: library, photo: second)
                }
            }
        }
        .padding(.horizontal)
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
    }
}
