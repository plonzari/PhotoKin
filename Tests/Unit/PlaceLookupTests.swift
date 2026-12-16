import MapKit
import Testing
@testable import PhotoKin

@MainActor
private final class FakePlaceResolver: PlaceResolving {
    var calls = 0
    var callback: (@MainActor (MKMapItem?) -> Void)?
    func resolve(_ location: CLLocation, locale: Locale, completion: @escaping @MainActor (MKMapItem?) -> Void) {
        calls += 1
        callback = completion
    }
    func cancel() {}
}

@MainActor
struct PlaceLookupTests {
    @Test
    func consentCoalescingEvictionAndLateResults() {
        let fake = FakePlaceResolver()
        let lookup = PlaceLookup(resolver: fake)
        let area = PhotoRadius(latitude: 0, longitude: 0, kilometers: 1)
        let locale = Locale(identifier: "en")
        let item = MKMapItem(location: CLLocation(latitude: 0, longitude: 0), address: nil)
        lookup.load(area, locale: locale, consent: false)
        #expect(fake.calls == 0)
        lookup.load(area, locale: locale, consent: true)
        lookup.load(area, locale: locale, consent: true)
        #expect(fake.calls == 1)
        fake.callback?(item)
        lookup.load(area, locale: locale, consent: true)
        #expect(fake.calls == 1)
        #expect(lookup.item === item)
        lookup.load(area, locale: Locale(identifier: "ro"), consent: true)
        #expect(lookup.item == nil)
        #expect(fake.calls == 2)
        lookup.clear()
        fake.callback?(item)
        #expect(lookup.item == nil)
        lookup.load(area, locale: locale, consent: true)
        fake.callback?(nil)
        #expect(lookup.failed)
        lookup.load(area, locale: locale, consent: true)
        #expect(fake.calls == 3)
        lookup.load(area, locale: locale, consent: false)
        #expect(!lookup.busy && !lookup.failed)
    }
}
