import Foundation
import SwiftUI

/// Global debug state and settings
final class DebugState: ObservableObject {

    // MARK: - Overlay Visibility

    @Published var showOverlay: Bool = true
    @Published var showPanel: Bool = false

    // MARK: - Sparkline Data

    @Published var volumeDriftHistory: SparklineData = SparklineData(capacity: 120)
    @Published var fpsHistory: SparklineData = SparklineData(capacity: 120)
    @Published var latencyHistory: SparklineData = SparklineData(capacity: 60)

    // MARK: - Profile Snapshot (for r_out(z) plot)

    @Published var profileSnapshot: [Double] = []

    // MARK: - Update from Simulation

    func update(from metrics: SimulationMetrics, profile: [Double]) {
        volumeDriftHistory.append(metrics.volumeDrift)
        fpsHistory.append(metrics.fps)
        latencyHistory.append(metrics.pencilLatencyMs)
        profileSnapshot = profile
    }

    // MARK: - Clear History

    func clearHistory() {
        volumeDriftHistory.clear()
        fpsHistory.clear()
        latencyHistory.clear()
        profileSnapshot = []
    }
}
