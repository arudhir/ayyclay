import SwiftUI

/// Debug control panel with sliders, buttons, and plots
struct DebugPanelView: View {
    @EnvironmentObject var simulationEngine: SimulationEngine
    @EnvironmentObject var debugState: DebugState

    @State private var recordingCountdown: Int = 0
    @StateObject private var experimentRunner = ExperimentRunner()

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("DEBUG PANEL")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)

                Spacer()

                Button(action: {
                    withAnimation {
                        debugState.showPanel = false
                    }
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.green.opacity(0.7))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.black)

            ScrollView {
                VStack(spacing: 16) {
                    // Simulation Controls
                    ControlSection(title: "SIMULATION") {
                        HStack(spacing: 8) {
                            DebugButton(title: simulationEngine.isPaused ? "Resume" : "Pause",
                                       icon: simulationEngine.isPaused ? "play.fill" : "pause.fill") {
                                simulationEngine.togglePause()
                            }

                            DebugButton(title: "Step", icon: "forward.frame.fill",
                                       disabled: !simulationEngine.isPaused) {
                                simulationEngine.stepOneFrame()
                            }
                        }

                        HStack(spacing: 8) {
                            DebugButton(title: "Reset", icon: "arrow.counterclockwise") {
                                simulationEngine.reset()
                            }

                            DebugButton(title: "Undo", icon: "arrow.uturn.backward") {
                                simulationEngine.undo()
                            }

                            DebugButton(title: "Redo", icon: "arrow.uturn.forward") {
                                simulationEngine.redo()
                            }
                        }

                        HStack(spacing: 8) {
                            DebugButton(title: simulationEngine.isRecording ? "Stop Rec" : "Record 5s",
                                       icon: simulationEngine.isRecording ? "stop.circle.fill" : "record.circle",
                                       color: simulationEngine.isRecording ? .red : .green) {
                                if simulationEngine.isRecording {
                                    simulationEngine.saveRecordingToFile()
                                } else {
                                    simulationEngine.startRecording()
                                }
                            }
                        }
                    }

                    // Parameter Sliders
                    ControlSection(title: "PARAMETERS") {
                        DebugSlider(title: "Wheel Speed", value: $simulationEngine.wheelSpeed, range: 0...1)
                        DebugSlider(title: "Water Level", value: $simulationEngine.waterLevel, range: 0...1)
                        DebugSlider(title: "Clay Firmness", value: $simulationEngine.clayFirmness, range: 0...1)
                        DebugSlider(title: "Compaction Rate", value: $simulationEngine.compactionRate, range: 0...1)
                    }

                    // Tool Selection
                    ControlSection(title: "TOOL") {
                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: 6) {
                            ForEach(ToolType.allCases, id: \.self) { tool in
                                ToolButton(tool: tool, isSelected: simulationEngine.currentTool == tool) {
                                    simulationEngine.currentTool = tool
                                }
                            }
                        }
                    }

                    // Sparkline Plots
                    ControlSection(title: "PLOTS") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Volume Drift %")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(.green.opacity(0.7))

                            SparklineView(data: debugState.volumeDriftHistory,
                                         color: abs(debugState.volumeDriftHistory.latest) > 1.0 ? .yellow : .green)
                                .frame(height: 40)

                            Text("r_out(z) Profile")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(.green.opacity(0.7))

                            ProfilePlotView(profile: debugState.profileSnapshot)
                                .frame(height: 60)
                        }
                    }

                    // Experiments
                    ControlSection(title: "EXPERIMENTS") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(experimentRunner.allExperiments.enumerated()), id: \.offset) { index, experiment in
                                ExperimentRow(
                                    experiment: experiment,
                                    isRunning: experimentRunner.isRunning && experimentRunner.currentExperiment?.name == experiment.name,
                                    result: experimentRunner.currentExperiment?.name == experiment.name ? experimentRunner.currentResult : .notStarted
                                ) {
                                    if experimentRunner.isRunning {
                                        experimentRunner.stopCurrentExperiment()
                                    } else {
                                        experimentRunner.runExperiment(at: index, engine: simulationEngine)
                                    }
                                }
                            }
                        }
                    }

                    Spacer(minLength: 20)
                }
                .padding(12)
            }
        }
        .background(Color.black.opacity(0.9))
        .overlay(
            Rectangle()
                .stroke(Color.green.opacity(0.5), lineWidth: 1)
        )
    }
}

// MARK: - Control Section

struct ControlSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.green)

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Debug Button

struct DebugButton: View {
    let title: String
    let icon: String
    var color: Color = .green
    var disabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))

                Text(title)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
            }
            .foregroundColor(disabled ? color.opacity(0.3) : color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(disabled ? 0.05 : 0.15))
            .cornerRadius(4)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(color.opacity(disabled ? 0.2 : 0.5), lineWidth: 1)
            )
        }
        .disabled(disabled)
    }
}

// MARK: - Debug Slider

struct DebugSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.green.opacity(0.7))

                Spacer()

                Text(String(format: "%.2f", value))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)
            }

            Slider(value: $value, in: range)
                .accentColor(.green)
        }
    }
}

// MARK: - Tool Button

struct ToolButton: View {
    let tool: ToolType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(tool.rawValue)
                .font(.system(size: 9, weight: isSelected ? .bold : .medium, design: .monospaced))
                .foregroundColor(isSelected ? .black : .green)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(isSelected ? Color.green : Color.green.opacity(0.1))
                .cornerRadius(4)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.green.opacity(0.5), lineWidth: 1)
                )
        }
    }
}

// MARK: - Sparkline View

struct SparklineView: View {
    let data: SparklineData
    var color: Color = .green

    var body: some View {
        GeometryReader { geometry in
            let points = data.points
            let minVal = data.min
            let maxVal = data.max
            let range = max(maxVal - minVal, 0.001)

            Path { path in
                guard points.count > 1 else { return }

                let stepX = geometry.size.width / CGFloat(points.count - 1)

                for (index, value) in points.enumerated() {
                    let x = CGFloat(index) * stepX
                    let normalizedY = (value - minVal) / range
                    let y = geometry.size.height * (1 - CGFloat(normalizedY))

                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(color, lineWidth: 1.5)

            // Zero line if applicable
            if minVal < 0 && maxVal > 0 {
                let zeroY = geometry.size.height * CGFloat(maxVal / range)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: zeroY))
                    path.addLine(to: CGPoint(x: geometry.size.width, y: zeroY))
                }
                .stroke(color.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .background(Color.green.opacity(0.05))
        .cornerRadius(4)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.green.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - Experiment Row

struct ExperimentRow: View {
    let experiment: any Experiment
    let isRunning: Bool
    let result: ExperimentResult
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                // Status indicator
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)

                Text("M\(experiment.milestone)")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(.green.opacity(0.5))

                Text(experiment.name)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.green)
                    .lineLimit(1)

                Spacer()

                Button(action: action) {
                    Image(systemName: isRunning ? "stop.fill" : "play.fill")
                        .font(.system(size: 10))
                        .foregroundColor(isRunning ? .red : .green)
                }
            }

            // Result text
            if case .running(let progress) = result {
                Text(progress)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.yellow)
            } else if case .passed(let details) = result {
                Text("PASS: \(details)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.green)
                    .lineLimit(2)
            } else if case .failed(let reason) = result {
                Text("FAIL: \(reason)")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.red)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(Color.green.opacity(0.05))
        .cornerRadius(4)
    }

    var statusColor: Color {
        switch result {
        case .passed: return .green
        case .failed: return .red
        case .running: return .yellow
        case .notStarted: return .gray
        }
    }
}

// MARK: - Profile Plot View

struct ProfilePlotView: View {
    let profile: [Double]

    var body: some View {
        GeometryReader { geometry in
            let maxRadius = profile.max() ?? 1.0

            // Draw clay profile (mirrored)
            Path { path in
                guard profile.count > 1 else { return }

                let centerX = geometry.size.width / 2
                let stepY = geometry.size.height / CGFloat(profile.count - 1)

                // Right side
                for (index, radius) in profile.enumerated() {
                    let y = geometry.size.height - CGFloat(index) * stepY
                    let x = centerX + CGFloat(radius / maxRadius) * (geometry.size.width / 2 - 10)

                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }

                // Left side (mirrored)
                for (index, radius) in profile.enumerated().reversed() {
                    let y = geometry.size.height - CGFloat(index) * stepY
                    let x = centerX - CGFloat(radius / maxRadius) * (geometry.size.width / 2 - 10)
                    path.addLine(to: CGPoint(x: x, y: y))
                }

                path.closeSubpath()
            }
            .fill(Color.green.opacity(0.2))
            .overlay(
                // Outline
                Path { path in
                    guard profile.count > 1 else { return }

                    let centerX = geometry.size.width / 2
                    let stepY = geometry.size.height / CGFloat(profile.count - 1)

                    // Right side only for clean outline
                    for (index, radius) in profile.enumerated() {
                        let y = geometry.size.height - CGFloat(index) * stepY
                        let x = centerX + CGFloat(radius / maxRadius) * (geometry.size.width / 2 - 10)

                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(Color.green, lineWidth: 1.5)
            )

            // Center axis
            Path { path in
                path.move(to: CGPoint(x: geometry.size.width / 2, y: 0))
                path.addLine(to: CGPoint(x: geometry.size.width / 2, y: geometry.size.height))
            }
            .stroke(Color.green.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
        }
        .background(Color.green.opacity(0.05))
        .cornerRadius(4)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.green.opacity(0.3), lineWidth: 1)
        )
    }
}

#Preview {
    HStack {
        Spacer()
        DebugPanelView()
            .frame(width: 300)
    }
    .background(Color.black)
    .environmentObject(SimulationEngine())
    .environmentObject(DebugState())
}
