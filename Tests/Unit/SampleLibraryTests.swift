import Testing
@testable import PhotoKin

@Test func sampleIdentitiesAreStableAndUnique() {
    let identities = SampleLibrary.items.map(\.id)
    #expect(identities == ["sample-mountain", "sample-leaf", "sample-mountain-copy"])
    #expect(Set(identities).count == identities.count)
}
