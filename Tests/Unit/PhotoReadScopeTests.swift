import Foundation
import Photos
import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct PhotoReadScopeTests {
    @Test
    func dateFilterUsesInclusiveCalendarDaysAndExcludesUnknownDates() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15)))
        let nextDay = try #require(calendar.date(byAdding: .day, value: 1, to: day))
        let range = try #require(PhotoDateRange(from: day, through: day, calendar: calendar))
        #expect(range.includes(day))
        #expect(range.includes(nextDay.addingTimeInterval(-1)))
        #expect(!range.includes(nextDay))
        #expect(!range.includes(nil))
        #expect(PhotoDateRange(from: nextDay, through: day, calendar: calendar) == nil)
    }

    @Test
    func foregroundKeepsFullAccessScopeWhenUnchanged() {
        let reader = DelayedReader()
        reader.authorization = .authorized
        let library = makeLibrary(reader)
        let original = library.scope
        library.revalidateOnForeground()
        #expect(library.scope == original)
        reader.hasPendingChange = true
        library.revalidateOnForeground()
        #expect(library.scope != original)
    }

    @Test
    func foregroundRevalidatesLimitedAccessAndRevocation() {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let original = library.scope
        reader.ids = ["other"]
        library.revalidateOnForeground()
        #expect(library.scope != original)
        #expect(library.photos.map(\.id) == ["other"])
        reader.authorization = .denied
        library.revalidateOnForeground()
        #expect(library.photos.isEmpty)
    }

    @Test
    func staleSeedIndexDoesNotSearchAroundADifferentPhoto() throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let original = try #require(library.photos.first)
        reader.ids = ["other", "seed"]
        #expect(library.candidates(for: original).isEmpty)
    }

    @Test(arguments: [0, 119, 120, 121, 201, 202])
    func pagingAndCandidateWindowRespectLibraryBounds(total: Int) throws {
        let reader = DelayedReader()
        reader.ids = (0..<total).map { "photo-\($0)" }
        let library = makeLibrary(reader)
        #expect(library.count == total)
        #expect(library.photos.count == min(total, PhotoLibrary.pageSize))
        library.showOlderPhotos()
        #expect(library.photos.count == min(total, PhotoLibrary.pageSize * 2))
        guard let seed = library.photos.first else { return }
        let candidates = library.candidates(for: seed)
        #expect(candidates.count == min(max(total - 1, 0), PhotoLibrary.searchLimit))
        #expect(!candidates.contains { $0.id == seed.id })
    }

    @Test(arguments: [
        PHAuthorizationStatus.limited, .authorized, .denied, .restricted
    ])
    func libraryChangeRejectsPendingImage(newAccess: PHAuthorizationStatus) async throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let original = library.scope
        let photo = try #require(library.photos.first)
        let load = Task { await library.image(for: photo, size: 336, in: original) }
        let request = await reader.nextRequest()
        #expect(!request.download)
        reader.authorization = newAccess
        reader.ids = newAccess == .limited ? ["other"] : ["seed", "other"]
        reader.onChange?()
        reader.deliver(request, .image(UIImage()))

        guard case .invalidated = await load.value else {
            Issue.record("An obsolete thumbnail was accepted")
            return
        }
        #expect(reader.cancelledAtDelivery == [true])
        #expect(!library.isCurrent(original))
        if newAccess == .denied || newAccess == .restricted {
            #expect(library.photos.isEmpty)
        }
    }

    @Test
    func notificationInvalidatesBeforeObserverReachesMainActor() async throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let original = library.scope
        let photo = try #require(library.photos.first)
        let load = Task { await library.image(for: photo, size: 336, in: original) }
        let request = await reader.nextRequest()
        reader.ids = ["other"]
        reader.hasPendingChange = true
        reader.deliver(request, .image(UIImage()))

        guard case .invalidated = await load.value else {
            Issue.record("An image completed while the selection-change notification was pending")
            return
        }
        #expect(library.photos.map(\.id) == ["other"])
    }

    @Test
    func previewOptOutRejectsLateSuccessAndAllowsLocalRetry() async throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let photo = try #require(library.photos.first)
        library.setDownloadsAllowed(true)
        let before = library.scope
        let preview = Task { await library.image(for: photo, size: 1600, fit: true, in: before) }
        let original = await reader.nextRequest()
        #expect(original.download)
        library.setDownloadsAllowed(false)
        reader.deliver(original, .image(UIImage()))
        guard case .invalidated = await preview.value else {
            Issue.record("Obsolete preview accepted")
            return
        }
        #expect(reader.cancelledAtDelivery == [true])

        let after = library.scope
        let retry = Task { await library.image(for: photo, size: 1600, fit: true, in: after) }
        let local = await reader.nextRequest()
        #expect(!local.download)
        reader.deliver(local, .image(UIImage()))
        guard case .image = await retry.value else { Issue.record("Expected an offline preview"); return }
    }

    @Test
    func changingFiltersCancelsAndRejectsAnInFlightImage() async throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let photo = try #require(library.photos.first)
        let original = library.scope
        let load = Task { await library.image(for: photo, size: 336, in: original) }
        let request = await reader.nextRequest()
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        let range = try #require(PhotoDateRange(from: day, through: day))
        library.setFilters(dateRange: range, albumID: nil)
        reader.deliver(request, .image(UIImage()))
        guard case .invalidated = await load.value else {
            Issue.record("An image from the previous filter scope was accepted")
            return
        }
        #expect(reader.cancelledAtDelivery == [true])
        #expect(library.photos.isEmpty)
    }

    @Test(arguments: [false, true])
    func optOutStopsSearchDuringSeedOrCandidateRead(duringCandidate: Bool) async throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let seed = try #require(library.photos.first)
        library.setDownloadsAllowed(true)
        let search = PhotoSearch()
        let request = PhotoSearchRequest(scope: library.scope)
        let work = Task {
            await search.run(request, seed: seed, library: library, feature: { _ in 1 }, score: { _, _ in 1 })
        }
        var pending = await reader.nextRequest()
        if duringCandidate {
            reader.deliver(pending, .image(UIImage()))
            pending = await reader.nextRequest()
        }
        library.setDownloadsAllowed(false)
        reader.deliver(pending, .image(UIImage()))
        await work.value
        #expect(reader.issued.map(\.download) == (duringCandidate ? [true, true] : [true]))
        #expect(reader.cancelledAtDelivery.last == true)
        #expect(search.matches.isEmpty)
        #expect(search.completedCount == 0)
    }

    @Test
    func staleFeatureCannotPublishIntoReplacementSearch() async throws {
        let reader = DelayedReader()
        let library = makeLibrary(reader)
        let seed = try #require(library.photos.first)
        let search = PhotoSearch()
        let original = PhotoSearchRequest(scope: library.scope)
        let gate = FeatureGate()
        let oldWork = Task {
            await search.run(original, seed: seed, library: library, feature: { _ in
                await gate.extract()
            }, score: { _, _ in 0.1 })
        }
        let seedRequest = await reader.nextRequest()
        reader.deliver(seedRequest, .image(UIImage()))
        let candidateRequest = await reader.nextRequest()
        reader.deliver(candidateRequest, .image(UIImage()))
        await gate.waitUntilPending()

        reader.onChange?() // Same IDs and authorization, with an edited asset.
        let replacement = PhotoSearchRequest(scope: library.scope)
        let newWork = Task {
            await search.run(replacement, seed: seed, library: library, feature: { _ in 1 }, score: { _, _ in 0.9 })
        }
        let newSeed = await reader.nextRequest()
        reader.deliver(newSeed, .image(UIImage()))
        let newCandidate = await reader.nextRequest()
        reader.deliver(newCandidate, .image(UIImage()))
        await newWork.value
        gate.finish()
        await oldWork.value

        #expect(search.request == replacement)
        #expect(search.phase == .finished)
        #expect(search.completedCount == 1)
        #expect(search.matches.map(\.score) == [0.9])
        #expect(VisualSimilarity.ranked(search.matches, threshold: 1).isEmpty)
        #expect(VisualSimilarity.ranked(search.matches, threshold: 0.8).count == 1)
        #expect(reader.issued.count == 4)
        #expect(reader.issued.allSatisfy { !$0.download })
    }

    @Test
    func imageBridgeHandlesImmediateAndRepeatedFinalCallbacks() async {
        let request = PhotoImageRequest { _ in Issue.record("A completed request was cancelled") }
        let result = await request.image(download: false) { handler in
            handler(UIImage(), [PHImageResultIsDegradedKey: true])
            handler(nil, [PHImageResultIsInCloudKey: true])
            handler(nil, [PHImageResultIsInCloudKey: true])
            return 7
        }
        guard case .cloudUnavailable = result else { Issue.record("Expected cloud-only result"); return }
    }

    @Test
    func imageBridgeCancellationIgnoresLateCallbacks() async {
        let (callbacks, available) = AsyncStream<PhotoImageRequest.Handler>.makeStream()
        let (cancellations, cancelled) = AsyncStream<PHImageRequestID>.makeStream()
        let bridge = PhotoImageRequest { id in cancelled.yield(id) }
        let task = Task {
            await bridge.image(download: true) { handler in
                available.yield(handler)
                return 8
            }
        }
        var requests = callbacks.makeAsyncIterator()
        guard let callback = await requests.next() else { Issue.record("No callback was registered"); return }
        task.cancel()
        var received = cancellations.makeAsyncIterator()
        let cancelledID = await received.next()
        #expect(cancelledID == 8)
        callback(UIImage(), nil)
        callback(nil, [PHImageCancelledKey: true])
        guard case .cancelled = await task.value else {
            Issue.record("Cancellation lost to a late callback")
            return
        }
    }

    private func makeLibrary(_ reader: DelayedReader) -> PhotoLibrary {
        let defaults = UserDefaults(suiteName: "PhotoKinTests-\(UUID())")!
        let library = PhotoLibrary(reader: reader, defaults: defaults)
        library.reload()
        return library
    }
}

@MainActor
private final class DelayedReader: PhotoLibraryReading {
    struct Request {
        let id = UUID()
        let download: Bool
    }

    var authorization: PHAuthorizationStatus = .limited
    var hasPendingChange = false
    var onChange: (@MainActor () -> Void)?
    var ids = ["seed", "other"]
    private(set) var issued: [Request] = []
    private(set) var cancelledAtDelivery: [Bool] = []
    private var pending: [UUID: CheckedContinuation<PhotoImageResult, Never>] = [:]
    private var unread = 0
    private var waiter: CheckedContinuation<Void, Never>?

    func requestAuthorization() async {}
    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int {
        hasPendingChange = false
        return dateRange == nil && albumID == nil ? ids.count : 0
    }

    func photos(in range: Range<Int>) -> [LibraryPhoto] {
        range.map { LibraryPhoto(id: ids[$0], index: $0, date: nil, isFavorite: false) }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult {
        let request = Request(download: download)
        let result: PhotoImageResult = await withCheckedContinuation { continuation in
            pending[request.id] = continuation
            issued.append(request)
            waiter?.resume()
            waiter = nil
        }
        cancelledAtDelivery.append(Task.isCancelled)
        return result
    }

    func nextRequest() async -> Request {
        if unread == issued.count {
            await withCheckedContinuation { waiter = $0 }
        }
        defer { unread += 1 }
        return issued[unread]
    }

    func deliver(_ request: Request, _ result: PhotoImageResult) {
        pending.removeValue(forKey: request.id)?.resume(returning: result)
    }
}

@MainActor
private final class FeatureGate {
    private var calls = 0
    private var extraction: CheckedContinuation<Int, Never>?
    private var started: CheckedContinuation<Void, Never>?

    func extract() async -> Int {
        calls += 1
        if calls == 1 { return 1 }
        return await withCheckedContinuation {
            extraction = $0
            started?.resume()
            started = nil
        }
    }

    func waitUntilPending() async {
        if extraction == nil { await withCheckedContinuation { started = $0 } }
    }

    func finish() {
        extraction?.resume(returning: 1)
        extraction = nil
    }
}
