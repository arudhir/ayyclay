import Foundation
import Combine
import QuartzCore

/// Fixed-timestep simulation engine with accumulator pattern
/// Runs at 120Hz simulation rate, decoupled from render refresh
final class SimulationEngine: ObservableObject {

    // MARK: - Configuration

    /// Target simulation timestep (120 Hz)
    static let targetSimHz: Double = 120.0
    static let fixedDt: Double = 1.0 / targetSimHz

    /// Maximum accumulated time to prevent spiral of death
    static let maxAccumulatedTime: Double = 0.1  // 100ms max catchup

    /// Maximum simulation steps per frame to prevent freezing
    static let maxStepsPerFrame: Int = 4

    // MARK: - Published State

    @Published private(set) var clayState: ClayState
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var isPaused: Bool = false

    // MARK: - Instrumentation

    @Published private(set) var metrics: SimulationMetrics = SimulationMetrics()

    // MARK: - Internal State

    private var displayLink: CADisplayLink?
    private var accumulator: Double = 0.0
    private var lastUpdateTime: CFTimeInterval = 0.0
    private var frameCount: Int = 0
    private var lastFPSUpdateTime: CFTimeInterval = 0.0
    private var stepsThisSecond: Int = 0
    private var lastStepsUpdateTime: CFTimeInterval = 0.0

    /// Ring buffer for debug traces
    private(set) var traceLog: RingBuffer<TraceEntry> = RingBuffer(capacity: 600)  // 5 seconds at 120Hz

    /// Step-by-step mode
    private var pendingSteps: Int = 0

    /// Undo/redo stacks
    private var undoStack: [ClayState] = []
    private var redoStack: [ClayState] = []
    private let maxUndoStates: Int = 60

    /// Recording
    @Published private(set) var isRecording: Bool = false
    private var recordingBuffer: [TraceEntry] = []
    private var recordingStartTime: CFTimeInterval = 0.0

    // MARK: - Tool & Input State

    @Published var currentTool: ToolType = .finger
    @Published var toolPosition: ToolPosition?
    @Published var wheelSpeed: Double = 0.5  // 0-1 normalized
    @Published var waterLevel: Double = 0.3  // 0-1 normalized
    @Published var clayFirmness: Double = 0.5  // 0-1 normalized
    @Published var compactionRate: Double = 0.2  // 0-1 normalized

    // MARK: - Initialization

    init(binCount: Int = 128) {
        self.clayState = ClayState(binCount: binCount)
    }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }

        isRunning = true
        lastUpdateTime = CACurrentMediaTime()
        lastFPSUpdateTime = lastUpdateTime
        lastStepsUpdateTime = lastUpdateTime
        frameCount = 0
        stepsThisSecond = 0

        // Create display link targeting 120Hz
        displayLink = CADisplayLink(target: self, selector: #selector(displayLinkFired))
        displayLink?.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        displayLink?.add(to: .main, forMode: .common)
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        isRunning = false
    }

    // MARK: - Pause / Step Controls

    func togglePause() {
        isPaused.toggle()
        if !isPaused {
            // Reset timing to avoid accumulator spike
            lastUpdateTime = CACurrentMediaTime()
            accumulator = 0.0
        }
    }

    func stepOneFrame() {
        guard isPaused else { return }
        pendingSteps += 1
    }

    // MARK: - Undo / Redo

    func saveUndoState() {
        redoStack.removeAll()
        undoStack.append(clayState)
        if undoStack.count > maxUndoStates {
            undoStack.removeFirst()
        }
    }

    func undo() {
        guard let previousState = undoStack.popLast() else { return }
        redoStack.append(clayState)
        clayState = previousState
    }

    func redo() {
        guard let nextState = redoStack.popLast() else { return }
        undoStack.append(clayState)
        clayState = nextState
    }

    // MARK: - Reset

    func reset() {
        saveUndoState()
        clayState = ClayState(binCount: clayState.binCount)
        accumulator = 0.0
        metrics = SimulationMetrics()
    }

    // MARK: - Recording

    func startRecording() {
        guard !isRecording else { return }
        isRecording = true
        recordingBuffer.removeAll()
        recordingStartTime = CACurrentMediaTime()
    }

    func stopRecording() -> [TraceEntry] {
        isRecording = false
        let result = recordingBuffer
        recordingBuffer.removeAll()
        return result
    }

    func saveRecordingToFile() {
        let traces = stopRecording()
        guard !traces.isEmpty else { return }

        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted

        if let data = try? encoder.encode(traces) {
            let filename = "pottery_trace_\(Int(Date().timeIntervalSince1970)).json"
            let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let fileURL = documentsPath.appendingPathComponent(filename)
            try? data.write(to: fileURL)
            print("Saved trace to: \(fileURL)")
        }
    }

    // MARK: - Display Link Callback

    @objc private func displayLinkFired(_ displayLink: CADisplayLink) {
        let currentTime = displayLink.timestamp
        let renderDt = currentTime - lastUpdateTime
        lastUpdateTime = currentTime

        // Update FPS counter
        frameCount += 1
        if currentTime - lastFPSUpdateTime >= 1.0 {
            metrics.fps = Double(frameCount) / (currentTime - lastFPSUpdateTime)
            frameCount = 0
            lastFPSUpdateTime = currentTime
        }

        // Update steps/second counter
        if currentTime - lastStepsUpdateTime >= 1.0 {
            metrics.simStepsPerSecond = stepsThisSecond
            stepsThisSecond = 0
            lastStepsUpdateTime = currentTime
        }

        metrics.renderDt = renderDt
        metrics.frameTimeMs = renderDt * 1000.0

        // Handle pause state
        if isPaused && pendingSteps == 0 {
            return
        }

        // Fixed timestep with accumulator
        if isPaused {
            // In step mode, just do one fixed step
            let stepsToRun = min(pendingSteps, Self.maxStepsPerFrame)
            for _ in 0..<stepsToRun {
                performSimulationStep(dt: Self.fixedDt, timestamp: currentTime)
            }
            pendingSteps -= stepsToRun
        } else {
            // Normal mode: accumulate time
            accumulator += min(renderDt, Self.maxAccumulatedTime)

            var stepsThisFrame = 0
            while accumulator >= Self.fixedDt && stepsThisFrame < Self.maxStepsPerFrame {
                performSimulationStep(dt: Self.fixedDt, timestamp: currentTime)
                accumulator -= Self.fixedDt
                stepsThisFrame += 1
                stepsThisSecond += 1
            }

            metrics.simStepsThisFrame = stepsThisFrame
        }
    }

    // MARK: - Simulation Step

    private func performSimulationStep(dt: Double, timestamp: CFTimeInterval) {
        metrics.simDt = dt

        // Reset per-step metrics
        var stepMetrics = StepMetrics()

        // 1. Apply tool input if present
        if let tool = toolPosition {
            applyToolInput(tool: tool, dt: dt, metrics: &stepMetrics)
        }

        // 2. Apply wheel rotation effects (future: centrifugal, etc.)
        applyWheelEffects(dt: dt)

        // 3. Enforce invariants
        enforceInvariants(metrics: &stepMetrics)

        // 4. Compute volume and drift
        let currentVolume = clayState.totalVolume
        if metrics.initialVolume == 0 {
            metrics.initialVolume = currentVolume
        }
        metrics.totalVolume = currentVolume
        metrics.volumeDrift = (currentVolume - metrics.initialVolume) / metrics.initialVolume * 100.0

        // 5. Update aggregate metrics
        metrics.maxDeltaRThisFrame = max(metrics.maxDeltaRThisFrame, stepMetrics.maxDeltaR)
        metrics.clampedRadiusCount += stepMetrics.clampedRadiusCount
        metrics.clampedVolumeCount += stepMetrics.clampedVolumeCount
        metrics.minRadiusOuter = clayState.minRadiusOuter

        // 6. Log trace
        let entry = TraceEntry(
            timestamp: timestamp,
            simDt: dt,
            volume: currentVolume,
            volumeDrift: metrics.volumeDrift,
            maxDeltaR: stepMetrics.maxDeltaR,
            toolZ: toolPosition?.zIndex,
            toolPressure: toolPosition?.pressure,
            wheelSpeed: wheelSpeed
        )
        traceLog.append(entry)

        if isRecording {
            recordingBuffer.append(entry)
            if timestamp - recordingStartTime >= 5.0 {
                saveRecordingToFile()
            }
        }
    }

    private func applyToolInput(tool: ToolPosition, dt: Double, metrics: inout StepMetrics) {
        // Map tool position to z index
        let zIndex = tool.zIndex
        guard zIndex >= 0 && zIndex < clayState.binCount else { return }

        // Gaussian falloff for tool influence
        let sigma = 3.0  // bins of influence
        let pressure = tool.pressure * (1.0 - clayFirmness * 0.8)  // firmness reduces effect

        // Compute penetration depth (tool radius vs clay radius)
        let toolRadius = tool.normalizedX * clayState.maxRadius
        let penetration = clayState.radiusOuter[zIndex] - toolRadius

        guard penetration > 0 else { return }  // No contact

        // Apply deformation with compliance
        let compliance = 0.1 * dt * 120.0  // Normalized to 120Hz
        let maxDeltaR = 0.5 * clayState.deltaZ  // Max change per step

        for i in 0..<clayState.binCount {
            let distance = abs(Double(i - zIndex))
            let falloff = exp(-distance * distance / (2.0 * sigma * sigma))

            var deltaR = -penetration * compliance * pressure * falloff

            // Clamp per-frame delta
            if abs(deltaR) > maxDeltaR {
                deltaR = deltaR.sign == .plus ? maxDeltaR : -maxDeltaR
                metrics.clampedRadiusCount += 1
            }

            clayState.radiusOuter[i] += deltaR
            metrics.maxDeltaR = max(metrics.maxDeltaR, abs(deltaR))
        }

        // Update tool metrics
        self.metrics.currentToolZIndex = zIndex
        self.metrics.currentToolPressure = tool.pressure
    }

    private func applyWheelEffects(dt: Double) {
        // Placeholder for wheel-related physics
        // Will add centrifugal effects, etc. in later milestones
    }

    private func enforceInvariants(metrics: inout StepMetrics) {
        for i in 0..<clayState.binCount {
            // Enforce non-negative radius
            if clayState.radiusOuter[i] < clayState.minRadius {
                clayState.radiusOuter[i] = clayState.minRadius
                metrics.clampedRadiusCount += 1
            }

            // Enforce maximum radius
            if clayState.radiusOuter[i] > clayState.maxRadius {
                clayState.radiusOuter[i] = clayState.maxRadius
                metrics.clampedRadiusCount += 1
            }

            // NaN/Inf detection
            if clayState.radiusOuter[i].isNaN || clayState.radiusOuter[i].isInfinite {
                clayState.radiusOuter[i] = clayState.defaultRadius
                metrics.nanInfCount += 1
            }
        }
    }
}

// MARK: - Supporting Types

struct StepMetrics {
    var maxDeltaR: Double = 0
    var clampedRadiusCount: Int = 0
    var clampedVolumeCount: Int = 0
    var nanInfCount: Int = 0
}

struct SimulationMetrics {
    // Frame timing
    var fps: Double = 0
    var frameTimeMs: Double = 0
    var renderDt: Double = 0
    var simDt: Double = 0
    var simStepsThisFrame: Int = 0
    var simStepsPerSecond: Int = 0

    // Volume tracking
    var totalVolume: Double = 0
    var initialVolume: Double = 0
    var volumeDrift: Double = 0  // Percentage

    // Deformation tracking
    var maxDeltaRThisFrame: Double = 0
    var minRadiusOuter: Double = 0
    var minThickness: Double = 0  // For hollow clay

    // Clamping counters
    var clampedRadiusCount: Int = 0
    var clampedVolumeCount: Int = 0
    var nanInfDetected: Int = 0

    // Tool state
    var currentToolZIndex: Int = 0
    var currentToolPressure: Double = 0

    // Input latency
    var pencilLatencyMs: Double = 0
}

struct TraceEntry: Codable {
    let timestamp: CFTimeInterval
    let simDt: Double
    let volume: Double
    let volumeDrift: Double
    let maxDeltaR: Double
    let toolZ: Int?
    let toolPressure: Double?
    let wheelSpeed: Double
}

enum ToolType: String, CaseIterable {
    case finger = "Finger"
    case rib = "Rib"
    case sponge = "Sponge"
    case needle = "Needle"
    case trimTool = "Trim"
}

struct ToolPosition {
    let normalizedX: Double  // 0-1, distance from center
    let normalizedY: Double  // 0-1, height from bottom
    let zIndex: Int          // Computed bin index
    let pressure: Double     // 0-1 from pencil
    let altitude: Double     // Pencil tilt (radians)
    let azimuth: Double      // Pencil rotation (radians)
    let timestamp: CFTimeInterval
}
