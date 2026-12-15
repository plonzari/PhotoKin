import Foundation
import SwiftUI

struct SettingsView: View {
    let library: PhotoLibrary
    @AppStorage("protectFavorites") private var protectFavorites = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Download from iCloud", isOn: Binding(
                        get: { library.allowsDownloads },
                        set: { library.setDownloadsAllowed($0) }
                    ))
                    Toggle("Protect favorites", isOn: $protectFavorites)
                } header: {
                    Text("Photo library")
                } footer: {
                    Text("iCloud downloads can use cellular data. Comparisons run on this iPhone. Photo removal requires your review and confirmation.")
                }

                NavigationLink("About") {
                    AboutView()
                }
            }
            .navigationTitle("Settings")
        }
    }
}

private struct AboutView: View {
    private let bundle = Bundle.main

    var body: some View {
        Form {
            Section {
                Text(PhotoKinCopy.dedication)
            }

            Section("Build information") {
                LabeledContent("Version", value: info("CFBundleShortVersionString"))
                LabeledContent("Build", value: info("CFBundleVersion"))
                LabeledContent("Bundle ID", value: bundle.bundleIdentifier ?? "Unavailable")
            }
        }
        .navigationTitle("About")
    }

    private func info(_ key: String) -> String {
        bundle.object(forInfoDictionaryKey: key) as? String ?? "Unavailable"
    }
}
