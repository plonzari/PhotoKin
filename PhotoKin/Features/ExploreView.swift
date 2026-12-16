import Photos
import PhotosUI
import SwiftUI
import UIKit

struct ExploreView: View {
    let library: PhotoLibrary
    var initialMode: SearchMode = .visual
    var title: String = "Explore"
    @State private var path: [LibraryPhoto] = []
    @State private var showingDateFilter = false
    @State private var startDate = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? Date()
    @State private var endDate = Date()
    @State private var filterByDate = false
    @State private var useRadius = false
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var kilometers = "5"
    private var radius: PhotoRadius? {
        guard useRadius, let lat = Double(latitude), let lon = Double(longitude),
              let km = Double(kilometers) else { return nil }
        let value = PhotoRadius(latitude: lat, longitude: lon, kilometers: km)
        return value.valid ? value : nil
    }
    @State private var selectedAlbumID: String?
    @Environment(\.openURL) private var openURL

    private let columns = [GridItem(.adaptive(minimum: 94), spacing: 10, alignment: .top)]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch library.access {
                case .authorized, .limited: browser
                case .notDetermined: accessPrompt
                case .denied:
                    ContentUnavailableView {
                        Label("Photos access is off", systemImage: "lock")
                    } description: {
                        Text("Allow selected photos or full access in Settings to use Explore.")
                    } actions: {
                        Button("Open Settings", action: openPhotoSettings)
                    }
                case .restricted:
                    ContentUnavailableView("Photos access restricted", systemImage: "lock")
                @unknown default:
                    ContentUnavailableView("Photos unavailable", systemImage: "photo")
                }
            }
            .navigationTitle(title)
            .toolbar {
                if library.access == .authorized || library.access == .limited {
                    Button("Filters", systemImage: "line.3.horizontal.decrease.circle") {
                        filterByDate = library.dateRange != nil
                        selectedAlbumID = library.albumID
                        latitude = ""
                        longitude = ""
                        useRadius = library.radius != nil
                        if let area = library.radius {
                            latitude = String(area.latitude)
                            longitude = String(area.longitude)
                            kilometers = String(area.kilometers)
                        }
                        if let range = library.dateRange {
                            startDate = range.start
                            endDate = range.end.addingTimeInterval(-1)
                        }
                        showingDateFilter = true
                    }
                }
            }
            .onChange(of: library.scope) {
                showingDateFilter = false
                latitude = ""
                longitude = ""
                useRadius = false
            }
            .sheet(isPresented: $showingDateFilter) {
                NavigationStack {
                    Form {
                        if library.access == .authorized {
                            Picker("Album", selection: $selectedAlbumID) {
                                Text("All photos").tag(String?.none)
                                ForEach(library.albums) { album in
                                    Text(album.title).tag(Optional(album.id))
                                }
                            }
                        }
                        Toggle("Filter by location", isOn: $useRadius)
                        if useRadius {
                            TextField("Latitude (−90 to 90)", text: $latitude)
                            TextField("Longitude (−180 to 180)", text: $longitude)
                            TextField("Radius in kilometers", text: $kilometers)
                            Text("Use decimal degrees with a decimal point. Photos without GPS are excluded. Coordinates stay on this iPhone.")
                                .font(.footnote)
                        }
                        Toggle("Filter by date", isOn: $filterByDate)
                        if filterByDate {
                            DatePicker("From", selection: $startDate, displayedComponents: .date)
                            DatePicker("Through", selection: $endDate, displayedComponents: .date)
                        }
                        if filterByDate && PhotoDateRange(from: startDate, through: endDate) == nil {
                            Text("The start date must be on or before the end date.")
                                .foregroundStyle(.secondary)
                        }
                        if filterByDate {
                            Text("Photos without a capture date are excluded when a date filter is active.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .navigationTitle("Filters")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showingDateFilter = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Apply") {
                                let range = filterByDate ? PhotoDateRange(from: startDate, through: endDate) : nil
                                library.setFilters(dateRange: range, albumID: selectedAlbumID, radius: radius)
                                showingDateFilter = false
                            }
                            .disabled((useRadius && radius == nil) || filterByDate && PhotoDateRange(from: startDate, through: endDate) == nil)
                        }
                        ToolbarItem(placement: .bottomBar) {
                            Button("Clear filters") {
                                library.setFilters(dateRange: nil, albumID: nil)
                                showingDateFilter = false
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: LibraryPhoto.self) { photo in
                PhotoSearchView(library: library, seed: photo, initialMode: initialMode)
            }
            .onChange(of: library.revision) { path.removeAll() }
        }
    }

    private var accessPrompt: some View {
        ContentUnavailableView {
            Label("Explore your photos", systemImage: "photo.on.rectangle")
        } description: {
            Text("Choose which Apple Photos PhotoKin can read. Comparisons happen on this iPhone.")
        } actions: {
            Button("Allow Photos Access") {
                Task { await library.requestAccess() }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var browser: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let area = library.radius {
                    Label("Within \(area.kilometers.formatted()) km", systemImage: "location")
                }
                if library.dateRange != nil {
                    Label("Date filter active", systemImage: "calendar")
                        .font(.footnote)
                }
                if let albumID = library.albumID {
                    Label(library.albums.first(where: { $0.id == albumID })?.title ?? "Album unavailable",
                          systemImage: "folder")
                        .font(.footnote)
                }
                if library.access == .limited {
                    Button("Manage selected photos", systemImage: "photo.badge.plus", action: manageLimitedAccess)
                    Text("Only selected photos are available. Albums require full Photos access.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if library.filtering {
                    ProgressView("Filtering locations")
                } else if library.photos.isEmpty {
                    ContentUnavailableView(
                        "No photos to browse",
                        systemImage: "photo",
                        description: Text(library.radius == nil && library.dateRange == nil && library.albumID == nil
                            ? "Add photos to Apple Photos or share more of your library with PhotoKin."
                            : "No accessible photos match the selected filters.")
                    )
                } else {
                    Text("Tap a photo to find similar ones.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(library.photos) { photo in
                            NavigationLink(value: photo) {
                                VStack(alignment: .leading, spacing: 4) {
                                    PhotoThumbnail(library: library, photo: photo)
                                    PlaceCaption(library: library, photo: photo)
                                    if let date = photo.date {
                                        Text(date, format: .dateTime.month(.abbreviated).day().year().hour().minute())
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(photo.title ?? photo.date?.formatted() ?? "Photo")
                        }
                    }
                    .id(library.revision)

                    Text("\(library.photos.count) of \(library.count) photos")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if library.photos.count < library.count {
                        Button("Show older photos", action: library.showOlderPhotos)
                            .buttonStyle(.bordered)
                    }
                }
            }
            .padding()
        }
    }

    private func manageLimitedAccess() {
        let windowScene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard let controller = windowScene?.keyWindow?.rootViewController else {
            openPhotoSettings()
            return
        }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller)
    }

    private func openPhotoSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

struct PhotoThumbnail: View {
    let library: PhotoLibrary
    let photo: LibraryPhoto
    @State private var thumbnail: UIImage?
    @State private var loadedScope: PhotoReadScope?
    @State private var initialScope: PhotoReadScope

    init(library: PhotoLibrary, photo: LibraryPhoto) {
        self.library = library
        self.photo = photo
        _initialScope = State(initialValue: library.scope)
    }

    var body: some View {
        let scope = library.scope
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                if loadedScope == scope, let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if photo.isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(.black.opacity(0.65), in: Circle())
                        .padding(4)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .background(.quaternary)
            .clipShape(.rect(cornerRadius: 9))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
        .task(id: scope) {
            thumbnail = nil
            let result = await library.image(for: photo, size: 336, in: scope, localOnly: scope != initialScope)
            if case let .image(loaded) = result, !Task.isCancelled, library.isCurrent(scope) {
                loadedScope = scope
                thumbnail = loaded
            }
        }
    }
}

struct PlaceCaption: View {
    let library: PhotoLibrary
    let photo: LibraryPhoto
    @State private var caption: (PhotoReadScope, String, String)?

    var body: some View {
        let scope = library.scope
        VStack(alignment: .leading) {
            if photo.live { Text("Live Photo") }
            if photo.burst { Text("Burst") }
            if let caption, caption.0 == scope, caption.1 == photo.id {
                Text(caption.2).lineLimit(2)
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .task(id: scope) {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            if let city = await library.city(for: photo, scope: scope) {
                caption = (scope, photo.id, city)
            }
        }
    }
}
