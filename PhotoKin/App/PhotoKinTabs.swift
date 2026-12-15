import SwiftUI

struct PhotoKinTabs: View {
    private enum Page: Hashable {
        case clean, subjects, aesthetics, explore, settings
    }

    @State private var page: Page = .clean
    @State private var cleanMode: SearchMode = .visual
    @State private var library = PhotoLibrary.forApp()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $page) {
            Tab("Clean", systemImage: "square.on.square", value: Page.clean) {
                GroupsView(library: library, mode: cleanMode, title: "Clean",
                           browse: { page = .explore }, switchMode: { cleanMode = $0 })
            }

            Tab("Subjects", systemImage: "person.crop.square", value: Page.subjects) {
                GroupsView(library: library, mode: .subject, title: "Subjects")
            }

            Tab("Aesthetics", systemImage: "paintpalette", value: Page.aesthetics) {
                GroupsView(library: library, mode: .appearance, title: "Aesthetics")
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
