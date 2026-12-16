import MapKit
import SwiftUI

@MainActor
protocol PlaceResolving {
    func resolve(_ location: CLLocation, locale: Locale, completion: @escaping @MainActor (MKMapItem?) -> Void)
    func cancel()
}

@MainActor
final class ApplePlaceResolver: PlaceResolving {
    private var request: MKReverseGeocodingRequest?

    func resolve(_ location: CLLocation, locale: Locale, completion: @escaping @MainActor (MKMapItem?) -> Void) {
        guard let lookup = MKReverseGeocodingRequest(location: location) else { completion(nil); return }
        request = lookup
        lookup.preferredLocale = locale
        lookup.getMapItems { result, _ in
            completion(result?.first)
        }
    }

    func cancel() {
        request?.cancel()
        request = nil
    }
}

// One visible photo, one temporary result. No prefetching or disk persistence.
@MainActor
@Observable
final class PlaceLookup {
    private let resolver: any PlaceResolving
    private var generation = 0
    private var key: String?
    private var retryAfter = Date.distantPast
    private(set) var item: MKMapItem?
    private(set) var busy = false
    private(set) var failed = false

    init(resolver: any PlaceResolving = ApplePlaceResolver()) { self.resolver = resolver }

    func clear() {
        generation += 1
        resolver.cancel()
        key = nil
        item = nil
        busy = false
        failed = false
    }

    func load(_ area: PhotoRadius, locale: Locale, consent: Bool) {
        guard consent, area.valid else { clear(); return }
        let identity = "\(area.latitude),\(area.longitude),\(locale.identifier)"
        guard identity != key || (failed && Date() >= retryAfter) else { return }
        clear()
        key = identity
        busy = true
        let current = generation
        let location = CLLocation(latitude: area.latitude, longitude: area.longitude)
        resolver.resolve(location, locale: locale) { [weak self] value in
            guard let self, self.generation == current else { return }
            self.busy = false
            self.item = value
            self.failed = value == nil
            if value == nil { self.retryAfter = Date().addingTimeInterval(10) }
        }
    }
}

struct PhotoPlaceView: View {
    let library: PhotoLibrary
    let source: LibraryPhoto
    let scope: PhotoReadScope
    let latitude: Double
    let longitude: Double
    @State private var kilometers = 5.0
    @State private var lookup = PlaceLookup()
    @State private var consent = false
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase

    private var area: PhotoRadius {
        PhotoRadius(latitude: latitude, longitude: longitude, kilometers: kilometers)
    }

    var body: some View {
        Form {
            if scope == library.scope {
                Section("Nearby photos") {
                    Stepper("Radius \(Int(kilometers)) km", value: $kilometers, in: 1...100)
                    Button("Filter library around this photo") {
                        guard library.isCurrent(scope) else { return }
                        library.setFilters(dateRange: library.dateRange, albumID: library.albumID, radius: area, source: source)
                    }
                    Text("Uses embedded GPS offline and keeps existing album and date filters.")
                }
                Section("Optional Apple Maps lookup") {
                    Text("Looking up this place sends the photo’s coordinates and language preference to Apple Maps over the internet. Loading the map also uses the network. The image is not sent. The result is kept in memory while this screen is open.")
                    Toggle("Allow lookup for this photo", isOn: $consent)
                    if consent {
                        Button("Look up place") {
                            guard library.isCurrent(scope) else { return }
                            lookup.load(area, locale: locale, consent: consent)
                        }
                        if lookup.busy { ProgressView("Looking up place") }
                        if lookup.failed { Text("Place unavailable. Check your connection and try again after 10 seconds.") }
                        if let item = lookup.item {
                            VStack(alignment: .leading) {
                                Map { Marker(item: item) }.frame(height: 240)
                                if let name = item.address?.shortAddress ?? item.name { Text(name) }
                            }
                        }
                        Button("Clear lookup") { reset() }
                    }
                }
            } else {
                Text("Photos access or filters changed. Return to the library.")
            }
        }
        .navigationTitle("Photo location")
        .onChange(of: consent) { if !consent { lookup.clear() } }
        .onChange(of: library.scope) { reset() }
        .onChange(of: phase) { if phase != .active { reset() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in reset() }
        .onDisappear { reset() }
    }

    private func reset() {
        consent = false
        lookup.clear()
    }
}
