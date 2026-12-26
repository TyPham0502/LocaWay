import SwiftUI

@main
struct LocaWayApp: App {
    @StateObject private var places = PlaceStore()
    @StateObject private var draft = RouteDraft()
    @StateObject private var model = SimulationModel(services: .current)

    var body: some Scene {
        WindowGroup { ContentView(model: model, places: places, draft: draft) }
    }
}
