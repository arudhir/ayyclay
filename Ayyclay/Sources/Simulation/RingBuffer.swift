import Foundation

/// Thread-safe ring buffer for debug traces and metrics history
struct RingBuffer<T> {
    private var buffer: [T?]
    private var writeIndex: Int = 0
    private var count: Int = 0
    let capacity: Int

    init(capacity: Int) {
        self.capacity = capacity
        self.buffer = Array(repeating: nil, count: capacity)
    }

    mutating func append(_ element: T) {
        buffer[writeIndex] = element
        writeIndex = (writeIndex + 1) % capacity
        count = min(count + 1, capacity)
    }

    /// Get all elements in order (oldest first)
    var allElements: [T] {
        guard count > 0 else { return [] }

        var result: [T] = []
        result.reserveCapacity(count)

        if count < capacity {
            // Buffer not yet wrapped
            for i in 0..<count {
                if let element = buffer[i] {
                    result.append(element)
                }
            }
        } else {
            // Buffer has wrapped
            for i in 0..<capacity {
                let index = (writeIndex + i) % capacity
                if let element = buffer[index] {
                    result.append(element)
                }
            }
        }

        return result
    }

    /// Get the last N elements (most recent)
    func last(_ n: Int) -> [T] {
        let elements = allElements
        let startIndex = max(0, elements.count - n)
        return Array(elements[startIndex...])
    }

    /// Get the most recent element
    var latest: T? {
        guard count > 0 else { return nil }
        let index = (writeIndex - 1 + capacity) % capacity
        return buffer[index]
    }

    /// Clear the buffer
    mutating func clear() {
        buffer = Array(repeating: nil, count: capacity)
        writeIndex = 0
        count = 0
    }

    /// Current number of elements
    var currentCount: Int {
        return count
    }

    /// Is the buffer full?
    var isFull: Bool {
        return count >= capacity
    }
}

// MARK: - Metrics History

/// Specialized ring buffer for sparkline data
struct SparklineData {
    private var values: RingBuffer<Double>
    let capacity: Int

    init(capacity: Int = 120) {
        self.capacity = capacity
        self.values = RingBuffer(capacity: capacity)
    }

    mutating func append(_ value: Double) {
        values.append(value)
    }

    var points: [Double] {
        return values.allElements
    }

    var min: Double {
        return points.min() ?? 0
    }

    var max: Double {
        return points.max() ?? 1
    }

    var latest: Double {
        return values.latest ?? 0
    }

    var average: Double {
        let pts = points
        guard !pts.isEmpty else { return 0 }
        return pts.reduce(0, +) / Double(pts.count)
    }

    mutating func clear() {
        values.clear()
    }
}
