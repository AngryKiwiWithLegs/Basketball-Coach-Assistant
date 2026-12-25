import Foundation

/// A play worked out in real time: who is where at any moment, given how far each one has to go
/// and how fast each one is.
struct Rehearsal {
    /// Metres per second. A firm chest pass.
    static let ballSpeed = 9.0

    /// What the court looks like at one moment.
    struct Frame {
        var step: Int
        var spots: [UUID: Spot]
        var ball: Spot?
        /// Nil while a pass is in the air.
        var holder: UUID?
        /// Who the ball is with or on its way to.
        var ballIsFor: UUID?
    }

    struct Flight {
        let from: UUID
        let to: UUID
        let leaves: Double
        let lands: Double
        let start: Spot
        let end: Spot
    }

    /// Times inside a stage count from its start.
    struct Stage {
        let start: Double
        let duration: Double
        fileprivate let spots: [UUID: Spot]
        fileprivate let runs: [UUID: (trail: Trail, speed: Double)]
        let holder: UUID?
        let flight: Flight?

        /// When the player reaches the end of the run, or nil without one.
        func arrival(of player: UUID) -> Double? {
            runs[player].map { $0.trail.length / $0.speed }
        }

        fileprivate func spot(of player: UUID, at time: Double) -> Spot? {
            guard let run = runs[player] else { return spots[player] }
            return run.trail.spot(at: time * run.speed)
        }
    }

    let stages: [Stage]
    let duration: Double
    private let attackers: Set<UUID>
    private let defenders: Set<UUID>

    init(_ play: Play) {
        var stages: [Stage] = []
        var clock = 0.0
        for (index, step) in play.steps.enumerated() {
            let spots = play.spots(before: index)
            var runs: [UUID: (trail: Trail, speed: Double)] = [:]
            for action in step.actions where action.isMove {
                guard let player = play.player(action.player), action.path.count >= 2 else { continue }
                runs[player.id] = (Trail(action.path), player.speed)
            }
            let holder = play.holder(before: index)
            var stage = Stage(start: clock, duration: 0, spots: spots, runs: runs, holder: holder, flight: nil)
            var flight: Flight?
            if let pass = step.pass, let target = pass.target {
                let leaves = step.passesBeforeMoving(pass.player) ? 0 : stage.arrival(of: pass.player) ?? 0
                flight = Rehearsal.flight(from: pass.player, to: target, leaving: leaves, in: stage)
            }
            let ends = runs.keys.compactMap { stage.arrival(of: $0) } + [flight?.lands ?? 0]
            stage = Stage(start: clock, duration: ends.max() ?? 0, spots: spots, runs: runs, holder: holder, flight: flight)
            stages.append(stage)
            clock += stage.duration
        }
        self.stages = stages
        duration = clock
        attackers = Set(play.players(.offense).map(\.id))
        defenders = Set(play.players(.defense).map(\.id))
    }

    /// The pass is thrown ahead of a moving receiver, to where ball and receiver meet.
    private static func flight(from passer: UUID, to target: UUID, leaving: Double, in stage: Stage) -> Flight? {
        guard let start = stage.spot(of: passer, at: leaving) else { return nil }
        var time = 0.0
        while time < 5, let spot = stage.spot(of: target, at: leaving + time) {
            if start.distance(to: spot) <= ballSpeed * time {
                return Flight(from: passer, to: target, leaves: leaving, lands: leaving + time, start: start, end: spot)
            }
            time += 0.01
        }
        return nil
    }

    func frame(at time: Double) -> Frame {
        let time = min(max(time, 0), duration)
        let index = stages.lastIndex { $0.start <= time } ?? 0
        guard stages.indices.contains(index) else { return Frame(step: 0, spots: [:]) }
        let stage = stages[index]
        let local = time - stage.start
        var spots: [UUID: Spot] = [:]
        for id in stage.spots.keys { spots[id] = stage.spot(of: id, at: local) }

        var frame = Frame(step: index, spots: spots, holder: stage.holder, ballIsFor: stage.holder)
        if let flight = stage.flight, local >= flight.leaves {
            frame.ballIsFor = flight.to
            if local < flight.lands {
                frame.holder = nil
                let share = (local - flight.leaves) / (flight.lands - flight.leaves)
                frame.ball = flight.start.toward(flight.end, share)
                return frame
            }
            frame.holder = flight.to
        }
        frame.ball = frame.holder.flatMap { spots[$0] }
        return frame
    }

    /// The nearest defender to an attacker, and how many metres away.
    func nearestDefender(to attacker: UUID, in frame: Frame) -> (id: UUID, distance: Double)? {
        guard attackers.contains(attacker), let spot = frame.spots[attacker] else { return nil }
        return defenders
            .compactMap { id in frame.spots[id].map { (id: id, distance: $0.distance(to: spot)) } }
            .min { ($0.distance, $0.id.uuidString) < ($1.distance, $1.id.uuidString) }
    }
}
