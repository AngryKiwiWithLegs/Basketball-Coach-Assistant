import Foundation

/// A place on the court, in metres. `x` runs from the left sideline to the right,
/// `y` from the baseline under the basket towards the halfway line.
struct Spot: Codable, Hashable {
    var x: Double
    var y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    func distance(to other: Spot) -> Double {
        hypot(other.x - x, other.y - y)
    }

    func toward(_ other: Spot, _ share: Double) -> Spot {
        Spot(x + (other.x - x) * share, y + (other.y - y) * share)
    }

    /// Kept far enough inside the lines for a player's marker to stay on the court.
    var insideCourt: Spot {
        Spot(min(max(x, 0.4), Court.width - 0.4), min(max(y, 0.4), Court.depth - 0.4))
    }
}

/// Half of a FIBA court. All sizes in metres.
enum Court {
    static let width = 15.0
    static let depth = 14.0
    static let hoop = Spot(7.5, 1.575)
    static let hoopRadius = 0.225
    static let backboardY = 1.2
    static let backboardWidth = 1.8
    static let paintWidth = 4.9
    static let paintDepth = 5.8
    static let circleRadius = 1.8
    static let threePointRadius = 6.75
    static let threePointInset = 0.9
    static let noChargeRadius = 1.25

    /// Where the straight part of the three-point line meets the arc.
    static var threePointCornerY: Double {
        let dx = hoop.x - threePointInset
        return hoop.y + (threePointRadius * threePointRadius - dx * dx).squareRoot()
    }
}

/// A run drawn on the court, measured along its length.
struct Trail {
    let spots: [Spot]
    let length: Double
    private let marks: [Double]

    init(_ spots: [Spot]) {
        self.spots = spots
        var marks = [0.0]
        for (a, b) in zip(spots, spots.dropFirst()) {
            marks.append(marks[marks.count - 1] + a.distance(to: b))
        }
        self.marks = marks
        length = marks[marks.count - 1]
    }

    /// The place reached after covering `distance` metres.
    func spot(at distance: Double) -> Spot {
        guard let first = spots.first, let last = spots.last else { return Court.hoop }
        if distance <= 0 { return first }
        if distance >= length { return last }
        let next = marks.firstIndex { $0 >= distance } ?? spots.count - 1
        let piece = marks[next] - marks[next - 1]
        return spots[next - 1].toward(spots[next], piece > 0 ? (distance - marks[next - 1]) / piece : 0)
    }

    /// The same run starting from another place. The far end stays where it was drawn.
    func starting(at start: Spot) -> [Spot] {
        guard let first = spots.first else { return [] }
        let dx = start.x - first.x, dy = start.y - first.y
        guard length > 0 else { return spots.map { _ in start } }
        return zip(spots, marks).map { spot, mark in
            let share = 1 - mark / length
            return Spot(spot.x + dx * share, spot.y + dy * share)
        }
    }

    /// A finger wobbles, and every wobble would count as extra distance. This evens the line out.
    /// Returns nil when the line is too short to be a run.
    static func smoothed(_ raw: [Spot]) -> [Spot]? {
        let trail = Trail(raw.map(\.insideCourt))
        guard raw.count >= 2, trail.length >= 0.5 else { return nil }
        let pieces = max(2, Int((trail.length / 0.3).rounded()))
        var spots = (0...pieces).map { trail.spot(at: trail.length * Double($0) / Double(pieces)) }
        for _ in 0..<3 {
            let before = spots
            for i in 1..<(spots.count - 1) {
                spots[i] = Spot((before[i - 1].x + before[i].x + before[i + 1].x) / 3,
                                (before[i - 1].y + before[i].y + before[i + 1].y) / 3)
            }
        }
        return spots
    }
}
