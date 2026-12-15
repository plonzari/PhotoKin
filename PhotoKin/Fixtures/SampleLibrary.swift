enum SampleLibrary {
    struct Item: Identifiable, Sendable {
        let id: String
        let title: String
        let symbol: String
    }

    static let items: [Item] = [
        Item(id: "sample-mountain", title: "Mountain illustration", symbol: "mountain.2"),
        Item(id: "sample-leaf", title: "Leaf illustration", symbol: "leaf"),
        Item(id: "sample-mountain-copy", title: "Mountain illustration copy", symbol: "mountain.2")
    ]
}
