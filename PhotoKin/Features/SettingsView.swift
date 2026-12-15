import Foundation
import SwiftUI

struct SettingsView: View {
    @AppStorage("protectFavorites") private var protectFavorites = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Photo library") {
                    Text("Library access will be available in a later version.")
                        .foregroundStyle(.secondary)
                    Toggle("Protect favorites", isOn: $protectFavorites)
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
