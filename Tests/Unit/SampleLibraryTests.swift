import Testing
@testable import PhotoKin

@Test func sampleIdentitiesAreStableAndUnique() {
    let identities = SampleLibrary.items.map(\.id)
    #expect(identities == ["sample-mountain", "sample-leaf"])
    #expect(Set(identities).count == identities.count)
}
