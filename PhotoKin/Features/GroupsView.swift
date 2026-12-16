import Photos
import SwiftUI

struct GroupsView: View {
    let library: PhotoLibrary
    let mode: SearchMode
    let title: String
    var browse: (() -> Void)? = nil
    var switchMode: (@MainActor @Sendable (SearchMode) -> Void)? = nil

    @AppStorage("visualSimilarityThreshold") private var visualThreshold = 0.45
    @AppStorage("momentSimilarityThreshold") private var momentThreshold = 0.45
    @AppStorage("subjectSimilarityThreshold") private var subjectThreshold = 0.45
    @AppStorage("appearanceSimilarityThreshold") private var appearanceThreshold = 0.7
    @AppStorage("protectFavorites") private var protectFavorites = true
    @State private var selected: [LibraryPhoto] = []
    @Environment(\.scenePhase) private var phase
    @State private var paused = false
    @State private var finder = PhotoGroups()
    @State private var request: PhotoSearchRequest?

    private var threshold: Binding<Double> {
        switch mode {
        case .visual: $visualThreshold
        case .moment: $momentThreshold
        case .subject: $subjectThreshold
        case .appearance: $appearanceThreshold
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if title == "Clean" {
                    Text(PhotoKinCopy.dedication)
                        .foregroundStyle(.secondary)
                }
                if library.access == .authorized || library.access == .limited {
                    Section {
                        if let switchMode {
                            Picker("Group type", selection: Binding(get: { mode }, set: switchMode)) {
                                Text("Possible duplicates").tag(SearchMode.visual)
                                Text("Same moment").tag(SearchMode.moment)
                            }
                            .pickerStyle(.segmented)
                        }
                        Slider(value: threshold, in: 0...1, step: 0.05) {
                            Text("Minimum similarity")
                        } minimumValueLabel: {
                            Text("Broader").font(.caption)
                        } maximumValueLabel: {
                            Text("Stricter").font(.caption)
                        }
                        Text("Minimum score \(threshold.wrappedValue.formatted(.percent))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if library.dateRange != nil { Text("Date filter active") }
                        if library.albumID != nil { Text("Album filter active") }
                        if library.radius != nil { Text("Location filter active") }
                        if library.count == 0 && !library.filtering { Text("No accessible photos in the current filters.") }
                        if library.access == .limited { Text("Selected Photos only. Paused scans restart without disk reuse.") }
                        if library.allowsDownloads { Text("Scanning may download many iCloud photos.") }
                        if library.filtering {
                            ProgressView("Filtering locations")
                        } else if finder.isRunning {
                            ProgressView("Analyzed \(finder.progress) of \(finder.total)",
                                         value: Double(finder.progress), total: Double(max(1, finder.total)))
                            Button("Pause scan") { request = nil }
                        } else if finder.isGrouping {
                            Button("Pause comparisons") { paused = true }
                        } else if paused && finder.completed {
                            Button("Resume comparisons") { paused = false }
                        } else {
                            Button(!finder.completed && finder.progress > 0 ? "Resume scan" : "Find groups") {
                                paused = false
                                finder.invalidate()
                                request = PhotoSearchRequest(scope: library.scope, mode: mode)
                            }
                        }
                        if let browse {
                            Button("Browse Photos", action: browse)
                        }
                    } footer: {
                        Text("Groups are suggestions. Review details before removal. Groups use accessible photos in the current filters. Scores are relative and comparisons happen on this iPhone.")
                    }

                    if finder.scope == library.scope {
                        if finder.cloudCount > 0 { Text("\(finder.cloudCount) require iCloud downloads.") }
                        if finder.reused > 0 { Text("Reused \(finder.reused) cached results.") }
                        if finder.unavailable > finder.cloudCount {
                            Text("\(finder.unavailable - finder.cloudCount) photos could not be analyzed.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if !selected.isEmpty {
                            NavigationLink("Review removal (\(selected.count))") {
                                PhotoRemovalReview(library: library, scope: library.scope, photos: selected)
                            }
                            Button("Clear selection") { selected = [] }
                        }
                        let groups = finder.groupedThreshold == threshold.wrappedValue ? finder.groups : []
                        ForEach(groups) { group in
                            Section {
                                ForEach(group.photos) { photo in
                                    VStack(alignment: .leading) {
                                        NavigationLink {
                                            PhotoSearchView(library: library, seed: photo, initialMode: mode)
                                        } label: {
                                            HStack {
                                                PhotoThumbnail(library: library, photo: photo)
                                                    .frame(width: 64, height: 64)
                                                if let date = photo.date {
                                                    Text(date, format: .dateTime.year().month().day().hour().minute())
                                                } else {
                                                    Text(photo.title ?? "Photo")
                                                }
                                                if photo.isFavorite {
                                                    Image(systemName: "heart.fill").accessibilityLabel("Favorite")
                                                }
                                            }
                                        }
                                        PlaceCaption(library: library, photo: photo)
                                        NavigationLink("Inspect photo") {
                                            PhotoPreview(library: library, photo: photo)
                                        }
                                        Toggle("Select for removal", isOn: Binding(
                                            get: { selected.contains(photo) },
                                            set: { include in
                                                selected.removeAll { $0.id == photo.id }
                                                if include { selected.append(photo) }
                                            }
                                        ))
                                        .disabled((protectFavorites && photo.isFavorite) || photo.modificationDate == nil)
                                    }
                                }
                            }
                        }
                        if finder.failed {
                            Text("Grouping failed. Try finding groups again.")
                        } else if finder.isGrouping {
                            ProgressView("Comparing photos", value: Double(finder.groupingProgress),
                                         total: Double(max(1, finder.total - finder.unavailable)))
                        } else if !finder.isRunning && finder.groupedThreshold == threshold.wrappedValue && groups.isEmpty {
                            Text("No groups at this threshold. Try a broader setting.")
                                .foregroundStyle(.secondary)
                        } else if !finder.isRunning && !finder.completed && finder.progress > 0 {
                            Text("Grouping paused. Full access allows reuse of saved analysis.")
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Section {
                        if library.access == .restricted {
                            Text("Photos access is restricted.")
                        } else if library.access == .denied {
                            Text("Allow Photos access in Settings to find groups.")
                        } else {
                            Text("Allow Photos access to find groups.")
                        }
                        if let browse {
                            Button("Browse Photos", action: browse)
                        } else if library.access == .notDetermined {
                            Button("Allow Photos Access") { Task { await library.requestAccess() } }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .onChange(of: library.submitting) { selected = [] }
            .onChange(of: selected) { library.reviewGeneration += 1 }
            .onChange(of: threshold.wrappedValue) { selected = [] }
            .onChange(of: protectFavorites) { selected = [] }
            .onChange(of: request) { selected = [] }
            .onChange(of: library.scope) { _, _ in
                request = nil
                paused = false
                selected = []
                finder.invalidate()
            }
            .onChange(of: mode) { _, _ in
                request = nil
                paused = false
                selected = []
                finder.invalidate()
            }
            .onChange(of: phase) {
                if phase == .background {
                    if finder.isRunning { request = nil }
                    if finder.isGrouping { paused = true }
                    selected = []
                }
            }
            .task(id: finder.completed && !paused ? threshold.wrappedValue : nil) {
                guard !paused, finder.completed, let request else { return }
                await finder.regroup(library: library, mode: request.mode,
                                     scope: request.scope, threshold: threshold.wrappedValue)
            }
            .task(id: request) {
                guard let request, !finder.completed else { return }
                await finder.scan(library: library, mode: mode, scope: request.scope)
            }
        }
    }
}
