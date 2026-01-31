import SwiftUI

/// Debug overlay showing real-time metrics
struct DebugOverlayView: View {
    @EnvironmentObject var simulationEngine: SimulationEngine
    @EnvironmentObject var inputManager: PencilInputManager
    @EnvironmentObject var debugState: DebugState

    private let labelWidth: CGFloat = 140
    private let valueWidth: CGFloat = 80

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top-left metrics panel
            VStack(alignment: .leading, spacing: 4) {
                // Performance section
                SectionHeader(title: "PERFORMANCE")

                MetricRow(label: "FPS", value: String(format: "%.1f", simulationEngine.metrics.fps))
                MetricRow(label: "Frame Time", value: String(format: "%.2f ms", simulationEngine.metrics.frameTimeMs))
                MetricRow(label: "Sim dt", value: String(format: "%.4f", simulationEngine.metrics.simDt))
                MetricRow(label: "Render dt", value: String(format: "%.4f", simulationEngine.metrics.renderDt))
                MetricRow(label: "Sim Steps/Frame", value: "\(simulationEngine.metrics.simStepsThisFrame)")
                MetricRow(label: "Sim Steps/Sec", value: "\(simulationEngine.metrics.simStepsPerSecond)")

                Divider().background(Color.green.opacity(0.5)).padding(.vertical, 4)

                // Input section
                SectionHeader(title: "INPUT")

                MetricRow(label: "Pencil Latency", value: String(format: "%.1f ms", inputManager.latencyEstimateMs))
                MetricRow(label: "Event Rate", value: String(format: "%.0f/s", inputManager.eventRate))
                MetricRow(label: "Input Type", value: inputManager.isPencilInput ? "Pencil" : "Finger")

                if let touch = inputManager.currentTouch {
                    MetricRow(label: "Pressure", value: String(format: "%.3f", touch.pressure))
                    MetricRow(label: "Altitude", value: String(format: "%.2f rad", touch.altitude))
                }

                Divider().background(Color.green.opacity(0.5)).padding(.vertical, 4)

                // Volume section
                SectionHeader(title: "CLAY STATE")

                MetricRow(label: "Volume", value: String(format: "%.4f", simulationEngine.metrics.totalVolume))
                MetricRow(label: "Volume Drift",
                         value: String(format: "%.3f%%", simulationEngine.metrics.volumeDrift),
                         warning: abs(simulationEngine.metrics.volumeDrift) > 1.0)
                MetricRow(label: "Min r_out", value: String(format: "%.4f", simulationEngine.metrics.minRadiusOuter))
                MetricRow(label: "Max |delta r|", value: String(format: "%.5f", simulationEngine.metrics.maxDeltaRThisFrame))

                Divider().background(Color.green.opacity(0.5)).padding(.vertical, 4)

                // Clamping section
                SectionHeader(title: "INVARIANTS")

                MetricRow(label: "Clamped Radius", value: "\(simulationEngine.metrics.clampedRadiusCount)",
                         warning: simulationEngine.metrics.clampedRadiusCount > 0)
                MetricRow(label: "Clamped Volume", value: "\(simulationEngine.metrics.clampedVolumeCount)",
                         warning: simulationEngine.metrics.clampedVolumeCount > 0)

                Divider().background(Color.green.opacity(0.5)).padding(.vertical, 4)

                // Tool section
                SectionHeader(title: "TOOL")

                MetricRow(label: "Current Tool", value: simulationEngine.currentTool.rawValue)
                MetricRow(label: "Tool Z Index", value: "\(simulationEngine.metrics.currentToolZIndex)")
                MetricRow(label: "Tool Pressure", value: String(format: "%.3f", simulationEngine.metrics.currentToolPressure))
                MetricRow(label: "Wheel Speed", value: String(format: "%.2f", simulationEngine.wheelSpeed))

                // Status indicators
                HStack(spacing: 8) {
                    StatusIndicator(label: "RUN", active: simulationEngine.isRunning && !simulationEngine.isPaused)
                    StatusIndicator(label: "PAUSE", active: simulationEngine.isPaused)
                    StatusIndicator(label: "REC", active: simulationEngine.isRecording, color: .red)
                }
                .padding(.top, 8)
            }
            .padding(12)
            .background(Color.black.opacity(0.75))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.green.opacity(0.5), lineWidth: 1)
            )

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onReceive(simulationEngine.$metrics) { metrics in
            debugState.update(from: metrics, profile: simulationEngine.clayState.radiusOuter)
        }
    }
}

// MARK: - Supporting Views

struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(.green)
            .padding(.bottom, 2)
    }
}

struct MetricRow: View {
    let label: String
    let value: String
    var warning: Bool = false

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .foregroundColor(.green.opacity(0.7))
                .frame(width: 120, alignment: .leading)

            Text(value)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(warning ? .yellow : .green)
                .frame(minWidth: 60, alignment: .trailing)
        }
    }
}

struct StatusIndicator: View {
    let label: String
    let active: Bool
    var color: Color = .green

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(active ? color : color.opacity(0.3))
                .frame(width: 8, height: 8)

            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(active ? color : color.opacity(0.5))
        }
    }
}

#Preview {
    ZStack {
        Color.black
        DebugOverlayView()
    }
    .environmentObject(SimulationEngine())
    .environmentObject(PencilInputManager())
    .environmentObject(DebugState())
}
