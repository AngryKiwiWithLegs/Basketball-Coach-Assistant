import Foundation

enum Team: String, Codable {
    case offense, defense
}

struct Player: Codable, Identifiable, Equatable {
    static let speeds = 2.0...8.0
    static let normalSpeed = 5.0

    var id = UUID()
    var team: Team
    var number: Int
    var start: Spot
    /// Metres per second.
    var speed = Player.normalSpeed
}

/// One thing one player does within a step.
struct Action: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        /// Any run. With the ball in hand it is a dribble.
        case run
        /// A run that ends in a screen.
        case screen
        case pass
    }

    var id = UUID()
    var player: UUID
    var kind: Kind
    /// For runs and screens.
    var path: [Spot] = []
    /// For passes.
    var target: UUID?

    var isMove: Bool { kind != .pass }
}

/// Everything in a step happens together. The next step starts when all of it is done.
struct Step: Codable, Identifiable, Equatable {
    var id = UUID()
    /// In the order they were drawn: a pass drawn after a player's run leaves at the end of that run.
    var actions: [Action] = []

    func move(of player: UUID) -> Action? {
        actions.first { $0.player == player && $0.isMove }
    }

    var pass: Action? {
        actions.first { $0.kind == .pass }
    }

    /// Whether this player passes first and runs afterwards.
    func passesBeforeMoving(_ player: UUID) -> Bool {
        guard let pass = actions.firstIndex(where: { $0.kind == .pass && $0.player == player }) else { return false }
        guard let move = actions.firstIndex(where: { $0.isMove && $0.player == player }) else { return true }
        return pass < move
    }
}

struct Play: Codable, Identifiable, Equatable {
    static let playersPerTeam = 5
    static let maxSteps = 12

    var id = UUID()
    var name: String
    /// Set on the plays that come with the app, so their names follow the app's language until renamed.
    var sample: Sample?
    var players: [Player] = []
    /// Who starts with the ball.
    var ballHolder: UUID?
    var steps: [Step] = [Step()]
    var updatedAt = Date.now

    func player(_ id: UUID) -> Player? {
        players.first { $0.id == id }
    }

    func players(_ team: Team) -> [Player] {
        players.filter { $0.team == team }
    }
}

// MARK: - Editing

extension Play {
    /// Adds a player with the lowest free number. Returns nil when the team is full.
    @discardableResult
    mutating func addPlayer(_ team: Team) -> UUID? {
        let taken = Set(players(team).map(\.number))
        guard let number = (1...Play.playersPerTeam).first(where: { !taken.contains($0) }) else { return nil }
        let attacker = Formation.offense[number - 1]
        let start = team == .offense ? attacker : attacker.toward(Court.hoop, 0.25)
        let player = Player(team: team, number: number, start: start)
        players.append(player)
        if team == .offense, ballHolder == nil { ballHolder = player.id }
        tidy()
        return player.id
    }

    mutating func removePlayer(_ id: UUID) {
        players.removeAll { $0.id == id }
        for i in steps.indices {
            steps[i].actions.removeAll { $0.player == id || $0.target == id }
        }
        if ballHolder == id { ballHolder = players(.offense).min { $0.number < $1.number }?.id }
        tidy()
    }

    mutating func moveStart(of id: UUID, to spot: Spot) {
        guard let i = players.firstIndex(where: { $0.id == id }) else { return }
        players[i].start = spot.insideCourt
        tidy()
    }

    mutating func setSpeed(of id: UUID, to speed: Double) {
        guard let i = players.firstIndex(where: { $0.id == id }) else { return }
        players[i].speed = min(max(speed, Player.speeds.lowerBound), Player.speeds.upperBound)
    }

    /// Returns how many later passes no longer worked and were taken out.
    @discardableResult
    mutating func giveBall(to id: UUID) -> Int {
        guard player(id)?.team == .offense else { return 0 }
        ballHolder = id
        return tidy()
    }

    /// Draws a run or screen, replacing the player's earlier one in this step.
    @discardableResult
    mutating func setMove(_ kind: Action.Kind, of id: UUID, along path: [Spot], in step: Int) -> Int {
        guard steps.indices.contains(step), kind != .pass, path.count >= 2 else { return 0 }
        if let i = steps[step].actions.firstIndex(where: { $0.player == id && $0.isMove }) {
            steps[step].actions[i].kind = kind
            steps[step].actions[i].path = path
        } else {
            steps[step].actions.append(Action(player: id, kind: kind, path: path))
        }
        return tidy()
    }

    /// Passes from whoever has the ball in this step, replacing the step's earlier pass.
    @discardableResult
    mutating func setPass(to target: UUID, in step: Int) -> Int {
        guard steps.indices.contains(step), let passer = holder(before: step),
              passer != target, player(target)?.team == .offense else { return 0 }
        if let i = steps[step].actions.firstIndex(where: { $0.kind == .pass }) {
            steps[step].actions[i].target = target
        } else {
            steps[step].actions.append(Action(player: passer, kind: .pass, target: target))
        }
        return tidy()
    }

    @discardableResult
    mutating func removeAction(_ id: UUID, in step: Int) -> Int {
        guard steps.indices.contains(step) else { return 0 }
        steps[step].actions.removeAll { $0.id == id }
        return tidy()
    }

    /// Adds an empty step after `index` and returns its place.
    @discardableResult
    mutating func addStep(after index: Int) -> Int? {
        guard steps.count < Play.maxSteps else { return nil }
        let place = min(index + 1, steps.count)
        steps.insert(Step(), at: place)
        return place
    }

    @discardableResult
    mutating func removeStep(_ index: Int) -> Int {
        guard steps.indices.contains(index) else { return 0 }
        steps.remove(at: index)
        if steps.isEmpty { steps = [Step()] }
        return tidy()
    }

    /// Who has the ball when a step begins.
    func holder(before step: Int) -> UUID? {
        steps.prefix(step).reduce(ballHolder) { holder, step in step.pass?.target ?? holder }
    }

    /// Where everyone stands when a step begins.
    func spots(before step: Int) -> [UUID: Spot] {
        var spots = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0.start) })
        for step in steps.prefix(step) {
            for action in step.actions where action.isMove {
                if let end = action.path.last { spots[action.player] = end }
            }
        }
        return spots
    }

    /// Whether the player has the ball while making this step's run.
    func isDribble(_ player: UUID, in step: Int) -> Bool {
        steps.indices.contains(step) && holder(before: step) == player && !steps[step].passesBeforeMoving(player)
    }

    /// Makes later steps follow from earlier ones after a change: every run starts where the player
    /// really is, only the player with the ball passes, and nobody screens while dribbling.
    @discardableResult
    private mutating func tidy() -> Int {
        var dropped = 0
        for s in steps.indices {
            let spots = spots(before: s)
            let holder = holder(before: s)
            let attackers = Set(players(.offense).map(\.id))
            let before = steps[s].actions.count
            steps[s].actions.removeAll { action in
                action.kind == .pass
                    && (action.player != holder || action.target == holder
                        || !attackers.contains(action.target ?? action.player))
            }
            dropped += before - steps[s].actions.count
            for a in steps[s].actions.indices where steps[s].actions[a].isMove {
                let id = steps[s].actions[a].player
                if let spot = spots[id], steps[s].actions[a].path.first != spot {
                    steps[s].actions[a].path = Trail(steps[s].actions[a].path).starting(at: spot)
                }
                if steps[s].actions[a].kind == .screen, isDribble(id, in: s) {
                    steps[s].actions[a].kind = .run
                }
            }
        }
        return dropped
    }
}
