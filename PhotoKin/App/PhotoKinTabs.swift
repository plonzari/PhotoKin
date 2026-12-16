import SwiftUI

struct PhotoKinTabs: View {
    private enum Page: Hashable {
        case clean, subjects, aesthetics, explore, settings
    }

    @State private var page: Page = .clean
    @State private var cleanMode: SearchMode = .visual
    @State private var library = PhotoLibrary.forApp()
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("protectFavorites") private var protectFavorites = true
    @AppStorage("visualSimilarityThreshold") private var visualSimilarityThreshold = 0.45
    @AppStorage("momentSimilarityThreshold") private var momentSimilarityThreshold = 0.45
    @AppStorage("subjectSimilarityThreshold") private var subjectSimilarityThreshold = 0.45
    @AppStorage("appearanceSimilarityThreshold") private var appearanceSimilarityThreshold = 0.7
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
        .safeAreaInset(edge: .top) {
            if !library.filterNotice.isEmpty { Text(library.filterNotice).font(.footnote) }
            if !library.removalStatus.isEmpty {
                Button(library.removalStatus) { library.removalStatus = "" }.disabled(library.submitting)
            }
        }
        .onChange(of: protectFavorites) { library.reviewGeneration += 1 }
        .onChange(of: visualSimilarityThreshold) { library.reviewGeneration += 1 }
        .onChange(of: momentSimilarityThreshold) { library.reviewGeneration += 1 }
        .onChange(of: subjectSimilarityThreshold) { library.reviewGeneration += 1 }
        .onChange(of: appearanceSimilarityThreshold) { library.reviewGeneration += 1 }
        .task { library.reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { library.reviewGeneration += 1 }
            if phase == .active { library.revalidateOnForeground() }
        }
    }
}
