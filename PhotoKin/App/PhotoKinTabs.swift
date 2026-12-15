import SwiftUI

struct PhotoKinTabs: View {
    private enum Page: Hashable {
        case clean, subjects, aesthetics, explore, settings
    }

    @State private var page: Page = .clean

    var body: some View {
        TabView(selection: $page) {
            Tab("Clean", systemImage: "square.on.square", value: Page.clean) {
                NavigationStack {
                    ScrollView {
                        VStack(spacing: 0) {
                            Text(PhotoKinCopy.dedication)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.top)

                            ContentUnavailableView(
                                "Find similar photos",
                                systemImage: "square.on.square",
                                description: Text("Duplicate and Same moment groups will appear here.")
                            )
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .navigationTitle("Clean")
                }
            }

            Tab("Subjects", systemImage: "person.crop.square", value: Page.subjects) {
                NavigationStack {
                    ContentUnavailableView(
                        "Same subject",
                        systemImage: "person.crop.square",
                        description: Text("Photos of the same subject will be grouped here.")
                    )
                    .navigationTitle("Subjects")
                }
            }

            Tab("Aesthetics", systemImage: "paintpalette", value: Page.aesthetics) {
                NavigationStack {
                    ContentUnavailableView(
                        "Same aesthetics",
                        systemImage: "paintpalette",
                        description: Text("Photos with a similar look will be grouped here.")
                    )
                    .navigationTitle("Aesthetics")
                }
            }

            Tab("Explore", systemImage: "magnifyingglass", value: Page.explore) {
                ExploreView(samples: SampleLibrary.items)
            }

            Tab("Settings", systemImage: "gearshape", value: Page.settings) {
                SettingsView()
            }
        }
    }
}
