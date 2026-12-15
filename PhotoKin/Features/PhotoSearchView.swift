import SwiftUI
import UIKit

struct PhotoSearchView: View {
    let library: PhotoLibrary
    let seed: LibraryPhoto

    @AppStorage("visualSimilarityThreshold") private var threshold = 0.45
    @State private var request: PhotoSearchRequest?
    @State private var search = PhotoSearch()
    @State private var initialRevision: Int

    init(library: PhotoLibrary, seed: LibraryPhoto) {
        self.library = library
        self.seed = seed
        _request = State(initialValue: PhotoSearchRequest(scope: library.scope))
        _initialRevision = State(initialValue: library.revision)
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
            guard let activeRequest else { return }
            await search.run(activeRequest, seed: seed, library: library) { image in
                try? await VisualSimilarity.feature(for: image)
            } score: { reference, comparison in
                guard let distance = try? reference.distance(to: comparison) else { return nil }
                return VisualSimilarity.score(forDistance: distance)
            }
        }
    }

    private func searchList(in scope: PhotoReadScope) -> some View {
        List {
            Section {
                NavigationLink {
                    PhotoPreview(library: library, photo: seed)
                } label: {
                    photoRow(seed, title: "Selected photo")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Similarity")
                        .font(.headline)
                    Slider(value: $threshold, in: 0...1, step: 0.05) {
                        Text("Minimum similarity")
                    } minimumValueLabel: {
                        Text("Broader").font(.caption)
                    } maximumValueLabel: {
                        Text("Stricter").font(.caption)
                    }
                    .accessibilityValue(threshold.formatted(.percent))
                    Text("Minimum score \(threshold.formatted(.percent))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Compares with up to \(PhotoLibrary.searchLimit) photos nearest this photo in date order. Scores indicate relative visual similarity.")
            }

            Section("Matches") {
                if search.request?.scope == scope {
                    let ranked = VisualSimilarity.ranked(search.matches, threshold: threshold)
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
                    ForEach(ranked) { match in
                        NavigationLink {
                            PhotoPreview(library: library, photo: match.photo)
                        } label: {
                            photoRow(match.photo, title: "Match score \(match.score.formatted(.percent.precision(.fractionLength(1))))")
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

    private func searchButton(in scope: PhotoReadScope) -> some View {
        Button("Search again") { request = PhotoSearchRequest(scope: scope) }
    }

    private func photoRow(_ photo: LibraryPhoto, title: String) -> some View {
        HStack(spacing: 12) {
            PhotoThumbnail(library: library, photo: photo)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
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
    @State private var requestedScope: PhotoReadScope
    @State private var initialRevision: Int
    @State private var loaded: (scope: PhotoReadScope, result: PhotoImageResult)?

    init(library: PhotoLibrary, photo: LibraryPhoto) {
        self.library = library
        self.photo = photo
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
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("Photo preview")
        case .cloudUnavailable:
            ContentUnavailableView("Preview requires iCloud downloads", systemImage: "icloud")
        case .unavailable, .invalidated, .cancelled:
            ContentUnavailableView("Preview unavailable", systemImage: "photo")
        }
    }
}
