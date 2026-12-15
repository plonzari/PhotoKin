import SwiftUI

@main
struct PhotoKinApp: App {
    var body: some Scene {
        WindowGroup {
            PhotoKinTabs()
        }
    }
}

enum PhotoKinCopy {
    static let dedication = "Inspired by Nicu"
}
