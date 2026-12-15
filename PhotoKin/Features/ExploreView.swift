import SwiftUI

struct ExploreView: View {
    let samples: [SampleLibrary.Item]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(samples) { sample in
                        Label(sample.title, systemImage: sample.symbol)
                    }
                } header: {
                    Text("Sample library")
                } footer: {
                    Text("Photo selection and similarity search will be available in a later version.")
                }
            }
            .navigationTitle("Explore")
        }
    }
}
