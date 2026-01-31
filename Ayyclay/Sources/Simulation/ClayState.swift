import Foundation

/// Axisymmetric clay state representation
/// Modeled as a 1D vertical profile sampled at N bins
struct ClayState {

    // MARK: - Configuration

    /// Number of vertical bins
    let binCount: Int

    /// Height of each bin in normalized units
    let deltaZ: Double

    /// Total height of the clay column
    let totalHeight: Double

    /// Minimum allowed radius (prevents negative)
    let minRadius: Double = 0.001

    /// Maximum allowed radius
    let maxRadius: Double = 1.0

    /// Default starting radius
    let defaultRadius: Double = 0.3

    // MARK: - State Arrays

    /// Outer radius at each height bin (solid clay for now)
    /// Index 0 = bottom (on bat), Index N-1 = top
    var radiusOuter: [Double]

    /// Compaction level at each bin (0 = loose, 1 = fully compressed)
    /// Affects how easily clay flows
    var compaction: [Double]

    /// Inner radius at each height bin (for hollow forms)
    /// When nil or zero, the clay is solid at that height
    var radiusInner: [Double]?

    // MARK: - Initialization

    init(binCount: Int = 128, totalHeight: Double = 1.0, initialShape: InitialShape = .cylinder) {
        self.binCount = binCount
        self.totalHeight = totalHeight
        self.deltaZ = totalHeight / Double(binCount)

        // Initialize based on shape
        switch initialShape {
        case .cylinder:
            self.radiusOuter = Array(repeating: defaultRadius, count: binCount)

        case .cone(let baseRadius, let topRadius):
            self.radiusOuter = (0..<binCount).map { i in
                let t = Double(i) / Double(binCount - 1)
                return baseRadius + (topRadius - baseRadius) * t
            }

        case .dome(let radius):
            self.radiusOuter = (0..<binCount).map { i in
                let t = Double(i) / Double(binCount - 1)
                let h = 1.0 - t
                return radius * sqrt(max(0, 1.0 - (1.0 - h) * (1.0 - h)))
            }

        case .lump(let baseRadius, let midRadius, let topRadius):
            self.radiusOuter = (0..<binCount).map { i in
                let t = Double(i) / Double(binCount - 1)
                if t < 0.5 {
                    // Bottom half: base to mid
                    let localT = t * 2.0
                    return baseRadius + (midRadius - baseRadius) * localT
                } else {
                    // Top half: mid to top
                    let localT = (t - 0.5) * 2.0
                    return midRadius + (topRadius - midRadius) * localT
                }
            }
        }

        // Initialize compaction (slightly compacted at bottom, looser at top)
        self.compaction = (0..<binCount).map { i in
            let t = Double(i) / Double(binCount - 1)
            return 0.3 * (1.0 - t)  // More compacted at bottom
        }

        // Inner radius starts as nil (solid)
        self.radiusInner = nil
    }

    // MARK: - Computed Properties

    /// Total volume of clay (solid: V = sum of pi * r^2 * dz)
    var totalVolume: Double {
        var volume = 0.0
        for i in 0..<binCount {
            let rOuter = radiusOuter[i]
            let rInner = radiusInner?[i] ?? 0.0
            let area = Double.pi * (rOuter * rOuter - rInner * rInner)
            volume += area * deltaZ
        }
        return volume
    }

    /// Minimum outer radius
    var minRadiusOuter: Double {
        return radiusOuter.min() ?? 0
    }

    /// Maximum outer radius
    var maxRadiusOuter: Double {
        return radiusOuter.max() ?? 0
    }

    /// Wall thickness at each bin (for hollow forms)
    var thickness: [Double]? {
        guard let inner = radiusInner else { return nil }
        return zip(radiusOuter, inner).map { $0 - $1 }
    }

    /// Minimum wall thickness
    var minThickness: Double? {
        return thickness?.min()
    }

    /// Height of z index i
    func heightAt(index: Int) -> Double {
        return (Double(index) + 0.5) * deltaZ
    }

    /// Z index for a given normalized height (0-1)
    func zIndexFor(normalizedHeight: Double) -> Int {
        let index = Int(normalizedHeight * Double(binCount))
        return max(0, min(binCount - 1, index))
    }

    // MARK: - Validation

    /// Check for NaN or Inf values
    var hasInvalidValues: Bool {
        for r in radiusOuter {
            if r.isNaN || r.isInfinite { return true }
        }
        if let inner = radiusInner {
            for r in inner {
                if r.isNaN || r.isInfinite { return true }
            }
        }
        return false
    }

    /// Count of values that would be negative without clamping
    mutating func enforcePositiveRadii() -> Int {
        var clampCount = 0
        for i in 0..<binCount {
            if radiusOuter[i] < minRadius {
                radiusOuter[i] = minRadius
                clampCount += 1
            }
            if let inner = radiusInner, inner[i] < 0 {
                radiusInner?[i] = 0
                clampCount += 1
            }
        }
        return clampCount
    }
}

// MARK: - Initial Shapes

extension ClayState {
    enum InitialShape {
        case cylinder
        case cone(baseRadius: Double, topRadius: Double)
        case dome(radius: Double)
        case lump(baseRadius: Double, midRadius: Double, topRadius: Double)
    }
}

// MARK: - Equatable for Undo/Redo

extension ClayState: Equatable {
    static func == (lhs: ClayState, rhs: ClayState) -> Bool {
        return lhs.radiusOuter == rhs.radiusOuter &&
               lhs.radiusInner == rhs.radiusInner &&
               lhs.compaction == rhs.compaction
    }
}
