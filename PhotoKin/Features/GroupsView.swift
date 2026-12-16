import Photos
import SwiftUI

struct GroupsView: View {
    let library: PhotoLibrary
    let mode: SearchMode
    let title: String
    var browse: (() -> Void)? = nil
    var switchMode: ((SearchMode) -> Void)? = nil

    @AppStorage("visualSimilarityThreshold") private var visualThreshold = 0.45
    @AppStorage("momentSimilarityThreshold") private var momentThreshold = 0.45
    @AppStorage("subjectSimilarityThreshold") private var subjectThreshold = 0.45
    @AppStorage("appearanceSimilarityThreshold") private var appearanceThreshold = 0.7
    @AppStorage("protectFavorites") private var protectFavorites = true
    @State private var selected: [LibraryPhoto] = []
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
                                Text("Duplicates").tag(SearchMode.visual)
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
                        if library.filtering {
                            ProgressView("Filtering locations")
                        } else if finder.isRunning {
                            ProgressView("Analyzed \(finder.progress) of \(finder.total)",
                                         value: Double(finder.progress), total: Double(max(1, finder.total)))
                            Button("Pause scan") { request = nil }
                        } else {
                            Button(!finder.completed && finder.progress > 0 ? "Resume scan" : "Find groups") {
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
                        if finder.unavailable > 0 {
                            Text("\(finder.unavailable) photos could not be analyzed.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if !selected.isEmpty {
                            NavigationLink("Review removal (\(selected.count))") {
                                PhotoRemovalReview(library: library, photos: selected)
                            }
                            Button("Clear selection") { selected = [] }
                        }
                        let groups = finder.groups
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
                        } else if !finder.isRunning && finder.completed && groups.isEmpty {
                            Text("No groups at this threshold. Try a broader setting.")
                                .foregroundStyle(.secondary)
                        } else if !finder.isRunning && !finder.completed && finder.progress > 0 {
                            Text("Grouping paused. Full access allows reuse of saved analysis.")
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Section {
                        Text("Allow Photos access to find groups.")
                        if let browse {
                            Button("Browse Photos", action: browse)
                        } else {
                            Button("Allow Photos Access") { Task { await library.requestAccess() } }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .onChange(of: threshold.wrappedValue) { selected = [] }
            .onChange(of: protectFavorites) { selected = [] }
            .onChange(of: request) { selected = [] }
            .onChange(of: library.scope) { _, _ in
                request = nil
                selected = []
                finder.invalidate()
            }
            .onChange(of: mode) { _, _ in
                request = nil
                selected = []
                finder.invalidate()
            }
            .task(id: finder.completed ? threshold.wrappedValue : nil) {
                guard finder.completed, let request else { return }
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
