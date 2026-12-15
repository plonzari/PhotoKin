import SwiftUI
import UIKit
import Vision

struct PhotoSearchView: View {
    let library: PhotoLibrary
    let seed: LibraryPhoto

    @AppStorage("visualSimilarityThreshold") private var threshold = 0.45
    @AppStorage("downloadCloudPhotos") private var download = false
    @State private var shouldSearch = true
    @State private var isSearching = true
    @State private var candidatesCount = 0
    @State private var completedCount = 0
    @State private var unavailableCount = 0
    @State private var message: String?
    @State private var matches: [PhotoMatch] = []

    var body: some View {
        List {
            Section {
                NavigationLink {
                    PhotoPreview(library: library, photo: seed, download: download)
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
                Text("Compares with up to \(PhotoLibrary.searchLimit) photos nearest this photo in date order.")
            }

            Section("Matches") {
                let ranked = VisualSimilarity.ranked(matches, threshold: threshold)
                if isSearching {
                    ProgressView(
                        "Compared \(completedCount) of \(candidatesCount)",
                        value: Double(completedCount),
                        total: Double(max(candidatesCount, 1))
                    )
                    Button("Cancel search") { shouldSearch = false }
                } else if let message {
                    Text(message).foregroundStyle(.secondary)
                } else if ranked.isEmpty {
                    Text("No matches at this threshold. Try moving the slider toward Broader.")
                        .foregroundStyle(.secondary)
                }

                if unavailableCount > 0 {
                    Text(download
                        ? "\(unavailableCount) photos could not be analyzed."
                        : "\(unavailableCount) photos were unavailable. Enable iCloud downloads in Settings to try cloud-only photos.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                ForEach(ranked) { match in
                    NavigationLink {
                        PhotoPreview(library: library, photo: match.photo, download: download)
                    } label: {
                        photoRow(match.photo, title: "Match score \(match.score.formatted(.percent.precision(.fractionLength(0))))")
                    }
                    .accessibilityIdentifier(match.photo.title.map { "similar-photo-result-\($0)" } ?? "similar-photo-result")
                }
            }
        }
        .navigationTitle("Similar Photos")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: shouldSearch) {
            if shouldSearch && isSearching {
                await compare()
            } else if !shouldSearch {
                isSearching = false
                message = "Search stopped. Matches found so far are shown below."
            }
        }
    }

    private func photoRow(_ photo: LibraryPhoto, title: String) -> some View {
        HStack(spacing: 12) {
            PhotoThumbnail(library: library, photo: photo, download: download)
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

    private func compare() async {
        let candidates = library.candidates(for: seed)
        candidatesCount = candidates.count
        completedCount = 0
        unavailableCount = 0
        matches = []
        let allowDownloads = download

        guard !candidates.isEmpty else {
            message = "Share at least one other photo to compare."
            isSearching = false
            return
        }
        guard let image = await library.image(for: seed, size: 384, fit: true, download: allowDownloads),
              let reference = try? await VisualSimilarity.feature(for: image) else {
            if !Task.isCancelled {
                message = "The selected photo could not be analyzed. If it’s in iCloud, enable downloads in Settings."
                isSearching = false
            }
            return
        }

        for photo in candidates {
            guard !Task.isCancelled else { return }
            let match = await compare(photo, to: reference, download: allowDownloads)
            guard !Task.isCancelled else { return }
            if let match { matches.append(match) } else { unavailableCount += 1 }
            completedCount += 1
        }

        isSearching = false
    }

    private func compare(_ photo: LibraryPhoto, to reference: FeaturePrintObservation, download: Bool) async -> PhotoMatch? {
        guard let image = await library.image(for: photo, size: 384, fit: true, download: download),
              let feature = try? await VisualSimilarity.feature(for: image),
              let distance = try? reference.distance(to: feature),
              let score = VisualSimilarity.score(forDistance: distance) else { return nil }
        return PhotoMatch(photo: photo, score: score)
    }
}

private struct PhotoPreview: View {
    let library: PhotoLibrary
    let photo: LibraryPhoto
    let download: Bool
    @State private var image: UIImage?
    @State private var loading = true

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel("Photo preview")
            } else if loading {
                ProgressView()
            } else {
                ContentUnavailableView("Preview unavailable", systemImage: "photo")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("Photo")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let loaded = await library.image(for: photo, size: 1600, fit: true, download: download)
            if !Task.isCancelled {
                image = loaded
                loading = false
            }
        }
    }
}
