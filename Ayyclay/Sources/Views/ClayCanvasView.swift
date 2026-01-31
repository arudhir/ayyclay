import SwiftUI
import UIKit

/// Main canvas view that handles pencil input and renders the clay profile
struct ClayCanvasView: View {
    @EnvironmentObject var simulationEngine: SimulationEngine
    @EnvironmentObject var inputManager: PencilInputManager

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // 2D Profile view
                ClayProfileView(
                    profile: simulationEngine.clayState.radiusOuter,
                    innerProfile: simulationEngine.clayState.radiusInner,
                    maxRadius: simulationEngine.clayState.maxRadius
                )
                .frame(width: geometry.size.width, height: geometry.size.height)

                // Touch indicator
                if let touch = inputManager.currentTouch {
                    TouchIndicatorView(touch: touch)
                }

                // Touch capture overlay
                TouchCaptureView()
                    .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .onAppear {
                // Set clay bounds for input normalization
                let clayWidth = min(geometry.size.width * 0.8, 400)
                let clayHeight = geometry.size.height * 0.8
                let clayX = (geometry.size.width - clayWidth) / 2
                let clayY = (geometry.size.height - clayHeight) / 2

                inputManager.canvasBounds = CGRect(
                    x: 0, y: 0,
                    width: geometry.size.width,
                    height: geometry.size.height
                )
                inputManager.clayBounds = CGRect(
                    x: clayX, y: clayY,
                    width: clayWidth, height: clayHeight
                )
            }
        }
    }
}

// MARK: - Clay Profile View (2D Debug Rendering)

struct ClayProfileView: View {
    let profile: [Double]
    let innerProfile: [Double]?
    let maxRadius: Double

    var body: some View {
        GeometryReader { geometry in
            let centerX = geometry.size.width / 2
            let clayHeight = geometry.size.height * 0.8
            let clayWidth = min(geometry.size.width * 0.6, 300)
            let offsetY = geometry.size.height * 0.1

            ZStack {
                // Background grid
                GridBackgroundView()
                    .opacity(0.3)

                // Wheel/bat indicator at bottom
                WheelIndicatorView()
                    .position(x: centerX, y: geometry.size.height - 20)

                // Clay profile
                Path { path in
                    guard profile.count > 1 else { return }

                    let stepY = clayHeight / CGFloat(profile.count - 1)

                    // Start at bottom right
                    let bottomY = offsetY + clayHeight
                    let bottomRadius = CGFloat(profile[0] / maxRadius) * (clayWidth / 2)

                    path.move(to: CGPoint(x: centerX + bottomRadius, y: bottomY))

                    // Right side (going up)
                    for (index, radius) in profile.enumerated() {
                        let y = bottomY - CGFloat(index) * stepY
                        let x = centerX + CGFloat(radius / maxRadius) * (clayWidth / 2)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }

                    // Across the top
                    let topRadius = CGFloat(profile.last! / maxRadius) * (clayWidth / 2)
                    path.addLine(to: CGPoint(x: centerX - topRadius, y: offsetY))

                    // Left side (going down, mirrored)
                    for (index, radius) in profile.enumerated().reversed() {
                        let y = bottomY - CGFloat(index) * stepY
                        let x = centerX - CGFloat(radius / maxRadius) * (clayWidth / 2)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }

                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.6, green: 0.45, blue: 0.35),
                            Color(red: 0.5, green: 0.35, blue: 0.25)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                // Clay outline
                Path { path in
                    guard profile.count > 1 else { return }

                    let stepY = clayHeight / CGFloat(profile.count - 1)
                    let bottomY = offsetY + clayHeight

                    // Right side
                    for (index, radius) in profile.enumerated() {
                        let y = bottomY - CGFloat(index) * stepY
                        let x = centerX + CGFloat(radius / maxRadius) * (clayWidth / 2)

                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(Color(red: 0.3, green: 0.2, blue: 0.15), lineWidth: 2)

                // Left side outline
                Path { path in
                    guard profile.count > 1 else { return }

                    let stepY = clayHeight / CGFloat(profile.count - 1)
                    let bottomY = offsetY + clayHeight

                    for (index, radius) in profile.enumerated() {
                        let y = bottomY - CGFloat(index) * stepY
                        let x = centerX - CGFloat(radius / maxRadius) * (clayWidth / 2)

                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(Color(red: 0.3, green: 0.2, blue: 0.15), lineWidth: 2)

                // Center axis (debug)
                Path { path in
                    path.move(to: CGPoint(x: centerX, y: offsetY))
                    path.addLine(to: CGPoint(x: centerX, y: offsetY + clayHeight))
                }
                .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

                // Height markers
                ForEach(0..<5) { i in
                    let y = offsetY + clayHeight * CGFloat(i) / 4
                    Text("\(100 - i * 25)%")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.white.opacity(0.4))
                        .position(x: 30, y: y)
                }
            }
        }
    }
}

// MARK: - Grid Background

struct GridBackgroundView: View {
    var body: some View {
        GeometryReader { geometry in
            let gridSize: CGFloat = 40

            Path { path in
                // Vertical lines
                var x: CGFloat = 0
                while x <= geometry.size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geometry.size.height))
                    x += gridSize
                }

                // Horizontal lines
                var y: CGFloat = 0
                while y <= geometry.size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geometry.size.width, y: y))
                    y += gridSize
                }
            }
            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
        }
    }
}

// MARK: - Wheel Indicator

struct WheelIndicatorView: View {
    var body: some View {
        ZStack {
            // Wheel base
            Ellipse()
                .fill(Color.gray.opacity(0.3))
                .frame(width: 200, height: 30)

            // Wheel rim
            Ellipse()
                .stroke(Color.gray.opacity(0.5), lineWidth: 2)
                .frame(width: 200, height: 30)

            Text("WHEEL")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.gray.opacity(0.6))
        }
    }
}

// MARK: - Touch Indicator

struct TouchIndicatorView: View {
    let touch: PencilTouchData

    var body: some View {
        ZStack {
            // Pressure ring
            Circle()
                .stroke(Color.white.opacity(0.5), lineWidth: 2)
                .frame(width: 20 + CGFloat(touch.pressure) * 40,
                       height: 20 + CGFloat(touch.pressure) * 40)

            // Center dot
            Circle()
                .fill(touch.isPencil ? Color.blue : Color.green)
                .frame(width: 12, height: 12)

            // Tilt indicator
            if touch.isPencil {
                Path { path in
                    let length: CGFloat = 30
                    let tiltX = cos(touch.azimuth) * sin(.pi/2 - touch.altitude) * length
                    let tiltY = sin(touch.azimuth) * sin(.pi/2 - touch.altitude) * length
                    path.move(to: .zero)
                    path.addLine(to: CGPoint(x: tiltX, y: tiltY))
                }
                .stroke(Color.white.opacity(0.7), lineWidth: 2)
            }
        }
        .position(touch.location)
    }
}

// MARK: - Touch Capture View (UIViewRepresentable)

struct TouchCaptureView: UIViewRepresentable {
    func makeUIView(context: Context) -> TouchCaptureUIView {
        let view = TouchCaptureUIView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: TouchCaptureUIView, context: Context) {
        // No updates needed
    }
}

/// UIView that captures pencil/touch input with coalesced touches
class TouchCaptureUIView: UIView {

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouches(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouches(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let inputManager = findInputManager() {
            inputManager.touchEnded()
        }
        updateSimulation(nil)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let inputManager = findInputManager() {
            inputManager.touchEnded()
        }
        updateSimulation(nil)
    }

    private func handleTouches(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first,
              let event = event else { return }

        // Get coalesced touches for higher precision
        let coalescedTouches = event.coalescedTouches(for: touch) ?? [touch]

        if let inputManager = findInputManager() {
            inputManager.processCoalescedTouches(coalescedTouches, in: self)

            // Update simulation with tool position
            if let currentTouch = inputManager.currentTouch,
               let engine = findSimulationEngine() {
                let toolPosition = inputManager.makeToolPosition(
                    from: currentTouch,
                    binCount: engine.clayState.binCount
                )
                engine.toolPosition = toolPosition
            }
        }
    }

    private func updateSimulation(_ toolPosition: ToolPosition?) {
        if let engine = findSimulationEngine() {
            engine.toolPosition = toolPosition
        }
    }

    // Find managers from environment (hacky but works for now)
    private func findInputManager() -> PencilInputManager? {
        // Walk up responder chain to find the hosting controller
        var responder: UIResponder? = self
        while let r = responder {
            if let host = r as? UIViewController {
                // Try to get from SwiftUI environment via hosting controller
                return (host as? EnvironmentProvider)?.inputManager
            }
            responder = r.next
        }
        return InputManagerSingleton.shared
    }

    private func findSimulationEngine() -> SimulationEngine? {
        return SimulationEngineSingleton.shared
    }
}

// MARK: - Singletons for UIKit access (temporary bridge)

class InputManagerSingleton {
    static var shared: PencilInputManager?
}

class SimulationEngineSingleton {
    static var shared: SimulationEngine?
}

protocol EnvironmentProvider {
    var inputManager: PencilInputManager? { get }
}

#Preview {
    ClayCanvasView()
        .environmentObject(SimulationEngine())
        .environmentObject(PencilInputManager())
        .background(Color.black)
}
