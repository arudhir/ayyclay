import SwiftUI

struct ContentView: View {
    @EnvironmentObject var simulationEngine: SimulationEngine
    @EnvironmentObject var inputManager: PencilInputManager
    @EnvironmentObject var debugState: DebugState

    var body: some View {
        // Bridge environment objects to singletons for UIKit access
        let _ = {
            InputManagerSingleton.shared = inputManager
            SimulationEngineSingleton.shared = simulationEngine
        }()
        GeometryReader { geometry in
            ZStack {
                // Background
                Color.black
                    .ignoresSafeArea()

                // Main canvas with clay profile
                ClayCanvasView()
                    .ignoresSafeArea()

                // Debug overlay (toggleable)
                if debugState.showOverlay {
                    DebugOverlayView()
                        .allowsHitTesting(false)
                }

                // Debug panel (toggleable)
                if debugState.showPanel {
                    DebugPanelView()
                        .frame(width: min(320, geometry.size.width * 0.3))
                        .transition(.move(edge: .trailing))
                        .zIndex(100)
                }

                // Toggle buttons
                VStack {
                    HStack {
                        Spacer()

                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                debugState.showOverlay.toggle()
                            }
                        }) {
                            Image(systemName: debugState.showOverlay ? "info.circle.fill" : "info.circle")
                                .font(.system(size: 24))
                                .foregroundColor(.white)
                                .padding(12)
                                .background(Color.black.opacity(0.5))
                                .clipShape(Circle())
                        }

                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                debugState.showPanel.toggle()
                            }
                        }) {
                            Image(systemName: debugState.showPanel ? "slider.horizontal.3" : "slider.horizontal.3")
                                .font(.system(size: 24))
                                .foregroundColor(debugState.showPanel ? .yellow : .white)
                                .padding(12)
                                .background(Color.black.opacity(0.5))
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                    Spacer()
                }
            }
        }
        .onAppear {
            simulationEngine.start()
        }
        .onDisappear {
            simulationEngine.stop()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(SimulationEngine())
        .environmentObject(PencilInputManager())
        .environmentObject(DebugState())
}
