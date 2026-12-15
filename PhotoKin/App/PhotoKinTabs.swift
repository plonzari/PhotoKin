import SwiftUI

struct PhotoKinTabs: View {
    private enum Page: Hashable {
        case clean, subjects, aesthetics, explore, settings
    }

    @State private var page: Page = .clean
    @State private var library = PhotoLibrary.forApp()
    @Environment(\.scenePhase) private var scenePhase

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
                                description: Text("Choose a photo and compare it with others on this iPhone.")
                            )

                            Button("Browse Photos", systemImage: "photo.on.rectangle") {
                                page = .explore
                            }
                            .buttonStyle(.borderedProminent)
                            .padding(.bottom)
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
                ExploreView(library: library)
            }

            Tab("Settings", systemImage: "gearshape", value: Page.settings) {
                SettingsView(library: library)
            }
        }
        .task { library.reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { library.revalidateOnForeground() }
        }
    }
}
