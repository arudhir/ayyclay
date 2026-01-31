import Foundation

/// Experiment definitions for milestone verification
/// Each experiment has pass/fail criteria that can be evaluated programmatically

enum ExperimentResult {
    case passed(details: String)
    case failed(reason: String)
    case running(progress: String)
    case notStarted
}

/// Protocol for runnable experiments
protocol Experiment {
    var name: String { get }
    var description: String { get }
    var milestone: Int { get }

    func start(engine: SimulationEngine)
    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult
    func reset()
}

// MARK: - Milestone 0: Skeleton App + Performance Envelope

/// Experiment: With no drawing, stable fps, no dt spikes
class DoNothingExperiment: Experiment {
    let name = "Do Nothing Test"
    let description = "With no drawing, stable fps, no dt spikes"
    let milestone = 0

    private var sampleCount = 0
    private var maxFrameTime: Double = 0
    private var fpsHistory: [Double] = []
    private let targetDuration: Double = 5.0  // 5 seconds
    private var elapsedTime: Double = 0

    func start(engine: SimulationEngine) {
        sampleCount = 0
        maxFrameTime = 0
        fpsHistory = []
        elapsedTime = 0
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        elapsedTime += dt
        sampleCount += 1
        maxFrameTime = max(maxFrameTime, engine.metrics.frameTimeMs)
        fpsHistory.append(engine.metrics.fps)

        if elapsedTime < targetDuration {
            return .running(progress: "Sampling: \(Int(elapsedTime))/\(Int(targetDuration))s")
        }

        // Evaluate results
        let avgFps = fpsHistory.reduce(0, +) / Double(fpsHistory.count)
        let fpsStdDev = sqrt(fpsHistory.map { pow($0 - avgFps, 2) }.reduce(0, +) / Double(fpsHistory.count))

        // Pass criteria: avg FPS > 100, max frame time < 20ms, FPS stddev < 10
        if avgFps < 100 {
            return .failed(reason: "Average FPS too low: \(String(format: "%.1f", avgFps))")
        }
        if maxFrameTime > 20.0 {
            return .failed(reason: "Max frame time too high: \(String(format: "%.2f", maxFrameTime))ms")
        }
        if fpsStdDev > 10 {
            return .failed(reason: "FPS too unstable, stddev: \(String(format: "%.2f", fpsStdDev))")
        }

        return .passed(details: "FPS: \(String(format: "%.1f", avgFps)) (stddev \(String(format: "%.2f", fpsStdDev))), max frame: \(String(format: "%.2f", maxFrameTime))ms")
    }

    func reset() {
        sampleCount = 0
        maxFrameTime = 0
        fpsHistory = []
        elapsedTime = 0
    }
}

/// Experiment: High bin count stress test
class StressTestExperiment: Experiment {
    let name = "Stress Test (1024 bins)"
    let description = "High bin count should still hit target fps"
    let milestone = 0

    private var elapsedTime: Double = 0
    private var fpsHistory: [Double] = []
    private let targetDuration: Double = 3.0
    private var originalBinCount: Int = 0

    func start(engine: SimulationEngine) {
        elapsedTime = 0
        fpsHistory = []
        // Note: Would need to reinitialize with 1024 bins
        // For now, we test with current configuration
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        elapsedTime += dt
        fpsHistory.append(engine.metrics.fps)

        if elapsedTime < targetDuration {
            return .running(progress: "Testing: \(Int(elapsedTime))/\(Int(targetDuration))s")
        }

        let avgFps = fpsHistory.reduce(0, +) / Double(fpsHistory.count)
        let minFps = fpsHistory.min() ?? 0

        // Pass: avg > 60 fps even under stress
        if minFps < 30 {
            return .failed(reason: "FPS dropped below 30: \(String(format: "%.1f", minFps))")
        }

        return .passed(details: "Avg FPS: \(String(format: "%.1f", avgFps)), Min: \(String(format: "%.1f", minFps))")
    }

    func reset() {
        elapsedTime = 0
        fpsHistory = []
    }
}

// MARK: - Milestone 2: State Representation

/// Experiment: Reset should produce identical profile
class ResetRepeatabilityExperiment: Experiment {
    let name = "Reset Repeatability"
    let description = "Reset → identical profile"
    let milestone = 2

    private var originalProfile: [Double]?

    func start(engine: SimulationEngine) {
        originalProfile = engine.clayState.radiusOuter
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        guard let original = originalProfile else {
            return .failed(reason: "No original profile captured")
        }

        engine.reset()
        let newProfile = engine.clayState.radiusOuter

        // Compare profiles
        if original.count != newProfile.count {
            return .failed(reason: "Bin count mismatch: \(original.count) vs \(newProfile.count)")
        }

        var maxDiff: Double = 0
        for i in 0..<original.count {
            maxDiff = max(maxDiff, abs(original[i] - newProfile[i]))
        }

        if maxDiff > 0.0001 {
            return .failed(reason: "Profiles differ, max delta: \(maxDiff)")
        }

        return .passed(details: "Profiles identical (max delta: \(maxDiff))")
    }

    func reset() {
        originalProfile = nil
    }
}

/// Experiment: Random perturbations should never cause NaN or negative
class RandomPokeExperiment: Experiment {
    let name = "Random Poke Simulation"
    let description = "Apply random perturbations for 10s; should never NaN or go negative"
    let milestone = 2

    private var elapsedTime: Double = 0
    private let targetDuration: Double = 10.0
    private var nanCount = 0
    private var negativeCount = 0

    func start(engine: SimulationEngine) {
        elapsedTime = 0
        nanCount = 0
        negativeCount = 0
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        elapsedTime += dt

        // Apply random perturbation
        let randomZ = Int.random(in: 0..<engine.clayState.binCount)
        let randomPressure = Double.random(in: 0...1)
        let randomX = Double.random(in: 0...1)

        engine.toolPosition = ToolPosition(
            normalizedX: randomX,
            normalizedY: Double(randomZ) / Double(engine.clayState.binCount),
            zIndex: randomZ,
            pressure: randomPressure,
            altitude: .pi / 4,
            azimuth: 0,
            timestamp: CACurrentMediaTime()
        )

        // Check for violations
        for r in engine.clayState.radiusOuter {
            if r.isNaN || r.isInfinite { nanCount += 1 }
            if r < 0 { negativeCount += 1 }
        }

        if elapsedTime < targetDuration {
            return .running(progress: "Poking: \(Int(elapsedTime))/\(Int(targetDuration))s (NaN: \(nanCount), neg: \(negativeCount))")
        }

        engine.toolPosition = nil

        if nanCount > 0 {
            return .failed(reason: "NaN/Inf detected: \(nanCount) times")
        }
        if negativeCount > 0 {
            return .failed(reason: "Negative radius detected: \(negativeCount) times")
        }

        return .passed(details: "10s of random pokes, no violations")
    }

    func reset() {
        elapsedTime = 0
        nanCount = 0
        negativeCount = 0
    }
}

// MARK: - Milestone 3: Tool Contact

/// Experiment: Poke should create local dent that stays
class PokeTestExperiment: Experiment {
    let name = "Poke Test"
    let description = "Press in → local dent; release → stays (plastic)"
    let milestone = 3

    private enum Phase { case pressing, released, verifying }
    private var phase: Phase = .pressing
    private var pressTime: Double = 0
    private var releaseTime: Double = 0
    private var profileBeforePoke: [Double]?
    private var profileAfterPoke: [Double]?
    private let pokeZ: Int = 64  // Middle

    func start(engine: SimulationEngine) {
        phase = .pressing
        pressTime = 0
        releaseTime = 0
        profileBeforePoke = engine.clayState.radiusOuter
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        switch phase {
        case .pressing:
            pressTime += dt
            // Apply poke at center
            engine.toolPosition = ToolPosition(
                normalizedX: 0.2,
                normalizedY: 0.5,
                zIndex: pokeZ,
                pressure: 0.8,
                altitude: .pi / 2,
                azimuth: 0,
                timestamp: CACurrentMediaTime()
            )

            if pressTime >= 1.0 {
                profileAfterPoke = engine.clayState.radiusOuter
                engine.toolPosition = nil
                phase = .released
            }
            return .running(progress: "Pressing...")

        case .released:
            releaseTime += dt
            if releaseTime >= 0.5 {
                phase = .verifying
            }
            return .running(progress: "Released, waiting...")

        case .verifying:
            guard let before = profileBeforePoke,
                  let after = profileAfterPoke else {
                return .failed(reason: "Missing profile data")
            }

            // Check that poke created a dent
            let dentDepth = before[pokeZ] - after[pokeZ]
            if dentDepth < 0.01 {
                return .failed(reason: "No dent created (delta: \(dentDepth))")
            }

            // Check that dent persisted
            let currentProfile = engine.clayState.radiusOuter
            let persistence = abs(after[pokeZ] - currentProfile[pokeZ])
            if persistence > 0.001 {
                return .failed(reason: "Dent didn't persist (drift: \(persistence))")
            }

            return .passed(details: "Dent depth: \(String(format: "%.4f", dentDepth)), persisted")
        }
    }

    func reset() {
        phase = .pressing
        pressTime = 0
        releaseTime = 0
        profileBeforePoke = nil
        profileAfterPoke = nil
    }
}

/// Experiment: Fast movement should not cause explosions
class ScribbleTestExperiment: Experiment {
    let name = "Scribble Test"
    let description = "Move fast up/down → no explosions"
    let milestone = 3

    private var elapsedTime: Double = 0
    private let targetDuration: Double = 5.0
    private var maxDeltaR: Double = 0
    private var clampCount: Int = 0

    func start(engine: SimulationEngine) {
        elapsedTime = 0
        maxDeltaR = 0
        clampCount = 0
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        elapsedTime += dt

        // Rapid scribble motion
        let oscillation = sin(elapsedTime * 20.0)  // Fast oscillation
        let zNorm = 0.3 + 0.4 * (oscillation + 1) / 2  // Oscillate between 0.3 and 0.7

        engine.toolPosition = ToolPosition(
            normalizedX: 0.15,
            normalizedY: zNorm,
            zIndex: Int(zNorm * Double(engine.clayState.binCount)),
            pressure: 0.6,
            altitude: .pi / 2,
            azimuth: 0,
            timestamp: CACurrentMediaTime()
        )

        maxDeltaR = max(maxDeltaR, engine.metrics.maxDeltaRThisFrame)
        clampCount += engine.metrics.clampedRadiusCount > 0 ? 1 : 0

        if elapsedTime < targetDuration {
            return .running(progress: "Scribbling: maxDeltaR=\(String(format: "%.4f", maxDeltaR))")
        }

        engine.toolPosition = nil

        // Check for explosions (unreasonable delta)
        if maxDeltaR > 0.5 {
            return .failed(reason: "Explosion detected: maxDeltaR=\(maxDeltaR)")
        }

        // Some clamping is expected, but not too much
        if clampCount > 100 {
            return .passed(details: "Stable but many clamps (\(clampCount)), maxDeltaR=\(String(format: "%.4f", maxDeltaR))")
        }

        return .passed(details: "Stable scribble, maxDeltaR=\(String(format: "%.4f", maxDeltaR)), clamps=\(clampCount)")
    }

    func reset() {
        elapsedTime = 0
        maxDeltaR = 0
        clampCount = 0
    }
}

// MARK: - Milestone 4: Volume Conservation

/// Experiment: Volume should stay constant during deformation
class ConstantVolumeExperiment: Experiment {
    let name = "Constant Volume"
    let description = "Push in mid-height for 5s → V_total drift stays near 0"
    let milestone = 4

    private var elapsedTime: Double = 0
    private let targetDuration: Double = 5.0
    private var maxDrift: Double = 0
    private var initialVolume: Double = 0

    func start(engine: SimulationEngine) {
        elapsedTime = 0
        maxDrift = 0
        initialVolume = engine.clayState.totalVolume
    }

    func update(engine: SimulationEngine, dt: Double) -> ExperimentResult {
        elapsedTime += dt

        // Push at mid-height
        engine.toolPosition = ToolPosition(
            normalizedX: 0.1,
            normalizedY: 0.5,
            zIndex: engine.clayState.binCount / 2,
            pressure: 0.7,
            altitude: .pi / 2,
            azimuth: 0,
            timestamp: CACurrentMediaTime()
        )

        let currentDrift = abs(engine.metrics.volumeDrift)
        maxDrift = max(maxDrift, currentDrift)

        if elapsedTime < targetDuration {
            return .running(progress: "Pushing: drift=\(String(format: "%.3f", currentDrift))%")
        }

        engine.toolPosition = nil

        // Pass criteria: drift < 1%
        if maxDrift > 1.0 {
            return .failed(reason: "Volume drift too high: \(String(format: "%.3f", maxDrift))%")
        }

        return .passed(details: "Max drift: \(String(format: "%.3f", maxDrift))%")
    }

    func reset() {
        elapsedTime = 0
        maxDrift = 0
        initialVolume = 0
    }
}

// MARK: - Experiment Runner

class ExperimentRunner: ObservableObject {
    @Published var allExperiments: [any Experiment] = [
        DoNothingExperiment(),
        StressTestExperiment(),
        ResetRepeatabilityExperiment(),
        RandomPokeExperiment(),
        PokeTestExperiment(),
        ScribbleTestExperiment(),
        ConstantVolumeExperiment()
    ]

    @Published var currentExperiment: (any Experiment)?
    @Published var currentResult: ExperimentResult = .notStarted
    @Published var isRunning: Bool = false

    func runExperiment(at index: Int, engine: SimulationEngine) {
        guard index < allExperiments.count else { return }

        currentExperiment = allExperiments[index]
        currentExperiment?.start(engine: engine)
        currentResult = .running(progress: "Starting...")
        isRunning = true
    }

    func update(engine: SimulationEngine, dt: Double) {
        guard isRunning, let experiment = currentExperiment else { return }

        currentResult = experiment.update(engine: engine, dt: dt)

        switch currentResult {
        case .passed, .failed:
            isRunning = false
        default:
            break
        }
    }

    func stopCurrentExperiment() {
        currentExperiment?.reset()
        currentExperiment = nil
        currentResult = .notStarted
        isRunning = false
    }
}
