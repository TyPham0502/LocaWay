import SwiftUI

/// App nhỏ trên Mac để ghép đôi iPhone với LocaWay qua cáp, không cần Xcode.
@main
struct SetupApp: App {
    var body: some Scene {
        Window("LocaWay Setup", id: "main") { SetupView() }
            .windowResizability(.contentSize)
    }
}
