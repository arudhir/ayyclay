import SwiftUI

@main
struct AyyClayApp: App {
    @StateObject private var simulationEngine = SimulationEngine()
    @StateObject private var inputManager = PencilInputManager()
    @StateObject private var debugState = DebugState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(simulationEngine)
                .environmentObject(inputManager)
                .environmentObject(debugState)
                .statusBarHidden(true)
        }
    }
}
