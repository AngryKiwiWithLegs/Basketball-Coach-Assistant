import Foundation

enum Formation: String, CaseIterable, Identifiable {
    case fiveOnFive, threeOnThree, empty

    var id: String { rawValue }

    /// Five out: point, two wings, two corners.
    static let offense = [Spot(7.5, 9.2), Spot(2.4, 7.0), Spot(12.6, 7.0), Spot(1.2, 2.2), Spot(13.8, 2.2)]

    private var playersPerTeam: Int {
        switch self {
        case .fiveOnFive: 5
        case .threeOnThree: 3
        case .empty: 0
        }
    }

    func play(named name: String) -> Play {
        var play = Play(name: name)
        for _ in 0..<playersPerTeam {
            play.addPlayer(.offense)
            play.addPlayer(.defense)
        }
        return play
    }
}

/// The plays that come with the app.
enum Sample: String, Codable, CaseIterable {
    case pickAndRoll, giveAndGo, backdoor

    var play: Play {
        switch self {
        case .pickAndRoll: pickAndRoll
        case .giveAndGo: giveAndGo
        case .backdoor: backdoor
        }
    }

    /// The point guard uses a screen, both defenders follow the ball, and the screener rolls free.
    private var pickAndRoll: Play {
        var b = Builder(self, offense: [Spot(7.5, 9.6), Spot(1.3, 3.0), Spot(13.7, 3.0), Spot(2.2, 7.4), Spot(10.4, 5.6)])
        b.move(.screen, .offense, 5, Spot(9.6, 7.2), Spot(8.7, 8.4))
        b.move(.run, .defense, 5, Spot(9.6, 6.2), Spot(9.3, 7.1))
        b.nextStep()
        b.move(.run, .offense, 1, Spot(8.7, 9.7), Spot(10.4, 8.6), Spot(11.2, 6.4))
        b.move(.run, .defense, 1, Spot(8.0, 9.2), Spot(9.4, 9.0), Spot(10.4, 7.6))
        b.move(.run, .defense, 5, Spot(10.0, 6.6), Spot(10.6, 5.6))
        b.nextStep()
        b.move(.run, .offense, 5, Spot(8.3, 6.0), Spot(7.8, 2.8))
        b.pass(to: 5)
        b.move(.run, .defense, 5, Spot(9.8, 4.4), Spot(8.8, 3.2))
        return b.play
    }

    /// Pass, cut past the defender, get the ball back at the basket.
    private var giveAndGo: Play {
        var b = Builder(self, offense: [Spot(7.5, 9.2), Spot(2.6, 6.6), Spot(12.6, 7.0), Spot(1.2, 2.2), Spot(13.8, 2.2)])
        b.pass(to: 2)
        b.move(.run, .offense, 1, Spot(8.2, 8.4), Spot(7.6, 6.2), Spot(6.9, 4.4))
        b.move(.run, .defense, 1, Spot(6.6, 7.4), Spot(7.6, 5.6))
        b.nextStep()
        b.move(.run, .offense, 1, Spot(7.0, 3.4), Spot(7.2, 2.4))
        b.pass(to: 1)
        b.move(.run, .defense, 1, Spot(7.8, 4.6), Spot(7.9, 3.4))
        return b.play
    }

    /// The defender jumps the passing lane, so the wing cuts behind.
    private var backdoor: Play {
        var b = Builder(self, offense: [Spot(8.2, 9.2), Spot(2.2, 5.6), Spot(12.8, 7.0), Spot(12.0, 3.4), Spot(13.8, 2.2)])
        b.move(.run, .offense, 2, Spot(2.8, 6.8), Spot(3.6, 7.8))
        b.move(.run, .defense, 2, Spot(3.8, 6.2), Spot(4.6, 7.6))
        b.nextStep()
        b.move(.run, .offense, 2, Spot(3.6, 6.4), Spot(4.8, 4.2), Spot(6.6, 2.6))
        b.pass(to: 2)
        b.move(.run, .defense, 2, Spot(5.0, 6.8), Spot(5.6, 5.0))
        return b.play
    }

    private struct Builder {
        var play: Play
        private var step = 0

        init(_ sample: Sample, offense: [Spot]) {
            play = Formation.fiveOnFive.play(named: "")
            play.sample = sample
            for (index, spot) in offense.enumerated() {
                play.moveStart(of: id(.offense, index + 1), to: spot)
                play.moveStart(of: id(.defense, index + 1), to: spot.toward(Court.hoop, 0.22))
            }
        }

        private func id(_ team: Team, _ number: Int) -> UUID {
            play.players.first { $0.team == team && $0.number == number }!.id
        }

        mutating func move(_ kind: Action.Kind, _ team: Team, _ number: Int, _ spots: Spot...) {
            let player = id(team, number)
            let from = play.spots(before: step)[player]!
            play.setMove(kind, of: player, along: Trail.smoothed([from] + spots)!, in: step)
        }

        mutating func pass(to number: Int) {
            play.setPass(to: id(.offense, number), in: step)
        }

        mutating func nextStep() {
            step = play.addStep(after: step)!
        }
    }
}
