import Foundation
import UIKit
import Combine

/// Manages Apple Pencil input with coalesced touches and latency tracking
final class PencilInputManager: ObservableObject {

    // MARK: - Published State

    /// Current touch position (nil if not touching)
    @Published private(set) var currentTouch: PencilTouchData?

    /// Whether pencil (vs finger) is being used
    @Published private(set) var isPencilInput: Bool = false

    /// Input event rate (events per second)
    @Published private(set) var eventRate: Double = 0

    /// Estimated input-to-sim latency in milliseconds
    @Published private(set) var latencyEstimateMs: Double = 0

    // MARK: - Metrics

    private var eventCount: Int = 0
    private var lastEventRateUpdate: CFTimeInterval = 0
    private var touchStartTime: CFTimeInterval = 0

    /// Ring buffer of recent touch events for analysis
    private(set) var touchHistory: RingBuffer<PencilTouchData> = RingBuffer(capacity: 120)

    // MARK: - Canvas Bounds (set by view)

    var canvasBounds: CGRect = .zero
    var clayBounds: CGRect = .zero  // The region where clay is rendered

    // MARK: - Process Touch Events

    /// Called with coalesced touches from the UIKit touch handler
    func processCoalescedTouches(_ touches: [UITouch], in view: UIView) {
        let currentTime = CACurrentMediaTime()

        for touch in touches {
            let location = touch.location(in: view)
            let previousLocation = touch.previousLocation(in: view)

            // Track if this is pencil input
            isPencilInput = touch.type == .pencil

            // Create touch data
            let touchData = PencilTouchData(
                location: location,
                previousLocation: previousLocation,
                normalizedLocation: normalizeLocation(location),
                pressure: isPencilInput ? touch.force / touch.maximumPossibleForce : 0.5,
                altitude: isPencilInput ? touch.altitudeAngle : .pi / 2,
                azimuth: isPencilInput ? touch.azimuthAngle(in: view) : 0,
                timestamp: touch.timestamp,
                phase: touch.phase,
                isPencil: isPencilInput,
                estimatedPropertiesExpectingUpdates: touch.estimatedPropertiesExpectingUpdates
            )

            // Update current touch
            currentTouch = touchData

            // Log to history
            touchHistory.append(touchData)

            // Update event count for rate calculation
            eventCount += 1

            // Calculate latency estimate
            let eventTime = touch.timestamp
            latencyEstimateMs = (currentTime - eventTime) * 1000.0
        }

        // Update event rate every second
        if currentTime - lastEventRateUpdate >= 1.0 {
            eventRate = Double(eventCount) / (currentTime - lastEventRateUpdate)
            eventCount = 0
            lastEventRateUpdate = currentTime
        }
    }

    /// Handle touch end/cancel
    func touchEnded() {
        currentTouch = nil
    }

    // MARK: - Coordinate Normalization

    /// Convert screen coordinates to normalized clay coordinates (0-1)
    private func normalizeLocation(_ location: CGPoint) -> CGPoint {
        guard clayBounds.width > 0 && clayBounds.height > 0 else {
            return CGPoint(x: 0.5, y: 0.5)
        }

        let x = (location.x - clayBounds.minX) / clayBounds.width
        let y = 1.0 - (location.y - clayBounds.minY) / clayBounds.height  // Flip Y (bottom = 0)

        return CGPoint(
            x: max(0, min(1, x)),
            y: max(0, min(1, y))
        )
    }

    /// Convert touch to tool position for simulation
    func makeToolPosition(from touch: PencilTouchData, binCount: Int) -> ToolPosition {
        let normalized = touch.normalizedLocation

        return ToolPosition(
            normalizedX: normalized.x,
            normalizedY: normalized.y,
            zIndex: Int(normalized.y * Double(binCount - 1)),
            pressure: touch.pressure,
            altitude: touch.altitude,
            azimuth: touch.azimuth,
            timestamp: touch.timestamp
        )
    }

    // MARK: - Analysis

    /// Get pressure values from recent history for smoothness analysis
    var recentPressures: [Double] {
        return touchHistory.last(30).map { $0.pressure }
    }

    /// Check if pressure ramp is monotonic (for testing)
    var isPressureMonotonic: Bool {
        let pressures = recentPressures
        guard pressures.count >= 3 else { return true }

        var increasing = true
        var decreasing = true

        for i in 1..<pressures.count {
            if pressures[i] < pressures[i-1] { increasing = false }
            if pressures[i] > pressures[i-1] { decreasing = false }
        }

        return increasing || decreasing
    }
}

// MARK: - Touch Data

struct PencilTouchData {
    let location: CGPoint
    let previousLocation: CGPoint
    let normalizedLocation: CGPoint
    let pressure: Double
    let altitude: Double      // Angle from surface (0 = flat, pi/2 = perpendicular)
    let azimuth: Double       // Rotation around perpendicular
    let timestamp: CFTimeInterval
    let phase: UITouch.Phase
    let isPencil: Bool
    let estimatedPropertiesExpectingUpdates: UITouch.Properties

    /// Velocity in points per second
    var velocity: CGPoint {
        // Approximate from position delta and typical touch rate
        let dt = 1.0 / 120.0  // Assume 120Hz
        return CGPoint(
            x: (location.x - previousLocation.x) / dt,
            y: (location.y - previousLocation.y) / dt
        )
    }

    /// Speed magnitude
    var speed: Double {
        return sqrt(velocity.x * velocity.x + velocity.y * velocity.y)
    }
}
