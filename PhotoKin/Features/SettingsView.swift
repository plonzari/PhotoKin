import Foundation
import SwiftUI
import Photos

struct SettingsView: View {
    let library: PhotoLibrary
    @AppStorage("protectFavorites") private var protectFavorites = true

    var body: some View {
        NavigationStack {
            Form {
                NavigationLink("About") { AboutView() }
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

                Section("Access and scanning") {
                    switch library.access {
                    case .authorized: Text("Full Photos access")
                    case .limited: Text("Limited access. Manage selected photos in Explore.")
                    case .notDetermined: Button("Allow Photos access") { Task { await library.requestAccess() } }
                    case .restricted: Text("Photos access is restricted.")
                    default: Text("Photos access is off.")
                    }
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("Open app settings", destination: url)
                    }
                    if library.inventoryTotal > 0 {
                        ProgressView("Inventory \(library.inventoryProgress) of \(library.inventoryTotal)",
                                     value: Double(library.inventoryProgress), total: Double(library.inventoryTotal))
                    }
                    Button("Stop searches and refresh inventory") { library.reload() }
                    Text("Start or pause analysis in Clean, Subjects or Aesthetics. Apple Maps lookup requires consent in the photo location view.")
                }

                Section("Analysis cache") {
                    Button("Clear cached analysis") { library.reload(clearCache: true) }
                    if library.inventoryFailed { Text("Cache unavailable. A pending clear may be incomplete. Free space, unlock the phone and retry. Clear cached analysis can reset a damaged cache.") }
                    Text("Full access allows reuse of local analysis after interruption. Clearing stops active searches and leaves Photos untouched.")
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
