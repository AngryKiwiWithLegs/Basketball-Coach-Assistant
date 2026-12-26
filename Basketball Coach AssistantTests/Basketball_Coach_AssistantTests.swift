import Foundation
import Testing
@testable import Basketball_Coach_Assistant

private func threeOnThree() -> (play: Play, o: [UUID], d: [UUID]) {
    let play = Formation.threeOnThree.play(named: "Test")
    return (play, play.players(.offense).map(\.id), play.players(.defense).map(\.id))
}

private func close(_ a: Double, _ b: Double, _ tolerance: Double = 0.02) -> Bool { abs(a - b) <= tolerance }

struct TimingTests {
    @Test func longerRunsTakeLonger() {
        var (play, o, _) = threeOnThree()
        play.moveStart(of: o[0], to: Spot(2, 12))
        play.moveStart(of: o[1], to: Spot(2, 10))
        play.setMove(.run, of: o[0], along: [Spot(2, 12), Spot(12, 12)], in: 0)
        play.setMove(.run, of: o[1], along: [Spot(2, 10), Spot(4, 10)], in: 0)
        let stage = Rehearsal(play).stages[0]
        #expect(close(stage.arrival(of: o[0])!, 2.0))
        #expect(close(stage.arrival(of: o[1])!, 0.4))
        #expect(close(stage.duration, 2.0))
    }

    @Test func aSlowerPlayerArrivesLater() {
        var (play, o, _) = threeOnThree()
        play.moveStart(of: o[0], to: Spot(2, 12))
        play.setMove(.run, of: o[0], along: [Spot(2, 12), Spot(12, 12)], in: 0)
        play.setSpeed(of: o[0], to: 2.5)
        let rehearsal = Rehearsal(play)
        #expect(close(rehearsal.duration, 4.0))
        #expect(close(rehearsal.frame(at: 2).spots[o[0]]!.x, 7))
    }

    @Test func stepsFollowEachOther() {
        var (play, o, _) = threeOnThree()
        play.moveStart(of: o[1], to: Spot(2, 10))
        play.setMove(.screen, of: o[1], along: [Spot(2, 10), Spot(7, 10)], in: 0)
        let second = play.addStep(after: 0)!
        play.setMove(.run, of: o[1], along: [Spot(7, 10), Spot(7, 5)], in: second)
        let rehearsal = Rehearsal(play)
        #expect(close(rehearsal.duration, 2.0))
        #expect(rehearsal.frame(at: 0.5).step == 0)
        #expect(rehearsal.frame(at: 1.5).step == 1)
        #expect(close(rehearsal.frame(at: 1.5).spots[o[1]]!.y, 7.5))
    }

    @Test func theDefenderClosesTheGapOnlyWhenFastEnough() {
        var (play, o, d) = threeOnThree()
        play.removePlayer(d[1])
        play.removePlayer(d[2])
        play.moveStart(of: o[0], to: Spot(2, 12))
        play.moveStart(of: d[0], to: Spot(2, 10))
        play.setMove(.run, of: o[0], along: [Spot(2, 12), Spot(10, 12)], in: 0)
        play.setMove(.run, of: d[0], along: [Spot(2, 10), Spot(10, 11)], in: 0)
        func gap(at time: Double) -> Double {
            let rehearsal = Rehearsal(play)
            return rehearsal.nearestDefender(to: o[0], in: rehearsal.frame(at: time))!.distance
        }
        let equal = gap(at: 1.5)
        play.setSpeed(of: d[0], to: 3)
        #expect(gap(at: 1.5) > equal + 2)
    }

    @Test func anEmptyPlayStandsStill() {
        let rehearsal = Rehearsal(Formation.empty.play(named: ""))
        #expect(rehearsal.duration == 0)
        #expect(rehearsal.frame(at: 3).spots.isEmpty)
        #expect(rehearsal.frame(at: 0).ball == nil)
    }
}

struct PassTests {
    @Test func theBallFliesAndChangesHands() {
        var (play, o, _) = threeOnThree()
        play.setPass(to: o[1], in: 0)
        let rehearsal = Rehearsal(play)
        #expect(rehearsal.frame(at: rehearsal.duration / 2).holder == nil)
        #expect(rehearsal.frame(at: rehearsal.duration / 2).ballIsFor == o[1])
        #expect(rehearsal.frame(at: rehearsal.duration).holder == o[1])
        #expect(play.holder(before: 1) == o[1])
    }

    @Test func aMovingReceiverIsLed() {
        var (play, o, _) = threeOnThree()
        play.moveStart(of: o[0], to: Spot(7.5, 9))
        play.moveStart(of: o[1], to: Spot(2, 9))
        play.setMove(.run, of: o[1], along: [Spot(2, 9), Spot(2, 2)], in: 0)
        play.setPass(to: o[1], in: 0)
        let rehearsal = Rehearsal(play)
        let flight = rehearsal.stages[0].flight!
        #expect(flight.end.y < 7)
        #expect(close(flight.start.distance(to: flight.end), Rehearsal.ballSpeed * (flight.lands - flight.leaves), 0.15))
        #expect(rehearsal.frame(at: flight.lands).spots[o[1]]!.distance(to: flight.end) < 0.1)
    }

    @Test func drawingOrderDecidesDriveAndKickOrGiveAndGo() {
        let run = [Spot(7.5, 9.2), Spot(7.5, 4.2)]
        var (drive, o, _) = threeOnThree()
        drive.setMove(.run, of: o[0], along: run, in: 0)
        drive.setPass(to: o[1], in: 0)
        #expect(drive.isDribble(o[0], in: 0))
        #expect(close(Rehearsal(drive).stages[0].flight!.leaves, 1.0))

        var (give, p, _) = threeOnThree()
        give.setPass(to: p[1], in: 0)
        give.setMove(.run, of: p[0], along: run, in: 0)
        #expect(!give.isDribble(p[0], in: 0))
        #expect(Rehearsal(give).stages[0].flight!.leaves == 0)
    }

    @Test func onlyAttackersReceive() {
        var (play, o, d) = threeOnThree()
        play.setPass(to: d[0], in: 0)
        play.setPass(to: o[0], in: 0)
        #expect(play.steps[0].pass == nil)
    }
}

struct EditingTests {
    @Test func freeNumbersAreUsedAgain() {
        var (play, o, _) = threeOnThree()
        play.removePlayer(o[1])
        let new = play.addPlayer(.offense)!
        #expect(play.player(new)?.number == 2)
        play.addPlayer(.offense)
        play.addPlayer(.offense)
        #expect(play.addPlayer(.offense) == nil)
    }

    @Test func laterRunsFollowAChangedStart() {
        var (play, o, _) = threeOnThree()
        play.setMove(.run, of: o[0], along: [Spot(7.5, 9.2), Spot(9, 7)], in: 0)
        let second = play.addStep(after: 0)!
        play.setMove(.run, of: o[0], along: [Spot(9, 7), Spot(8, 3)], in: second)
        play.moveStart(of: o[0], to: Spot(5, 10))
        #expect(play.steps[0].move(of: o[0])!.path.first == Spot(5, 10))
        #expect(play.steps[0].move(of: o[0])!.path.last == Spot(9, 7))
        play.setMove(.run, of: o[0], along: [Spot(5, 10), Spot(11, 6)], in: 0)
        #expect(play.steps[1].move(of: o[0])!.path.first == Spot(11, 6))
        #expect(play.steps[1].move(of: o[0])!.path.last == Spot(8, 3))
    }

    @Test func passesThatNoLongerWorkAreTakenOut() {
        var (play, o, _) = threeOnThree()
        play.setPass(to: o[1], in: 0)
        let second = play.addStep(after: 0)!
        play.setPass(to: o[2], in: second)
        let dropped = play.removeAction(play.steps[0].pass!.id, in: 0)
        #expect(dropped == 1)
        #expect(play.steps[1].pass == nil)
        #expect(play.holder(before: 2) == o[0])
    }

    @Test func removingTheBallHandlerHandsTheBallOn() {
        var (play, o, _) = threeOnThree()
        play.removePlayer(o[0])
        #expect(play.ballHolder == o[1])
    }

    @Test func nobodyScreensWhileDribbling() {
        var (play, o, _) = threeOnThree()
        play.setMove(.screen, of: o[0], along: [Spot(7.5, 9.2), Spot(9, 7)], in: 0)
        #expect(play.steps[0].move(of: o[0])?.kind == .run)
    }

    @Test func smoothingKeepsTheEndsAndDropsWobble() {
        let raw = (0...40).map { Spot(2 + Double($0) * 0.2, 6 + ($0 % 2 == 0 ? 0.15 : -0.15)) }
        let line = Trail.smoothed(raw)!
        #expect(line.first == raw.first)
        #expect(line.last == raw.last)
        #expect(Trail(line).length < 8.6)
        #expect(Trail(raw).length > 13)
        #expect(Trail.smoothed([Spot(3, 3), Spot(3.1, 3)]) == nil)
    }

    @Test func undoAndRedoGoThroughRealSteps() {
        var (play, o, _) = threeOnThree()
        var history = History<Play>()
        let first = play
        play.setPass(to: o[1], in: 0)
        history.record(first, replacedBy: play)
        let second = play
        play.moveStart(of: o[2], to: Spot(10, 10))
        history.record(second, replacedBy: play)
        let third = play
        play = history.undo(from: play)!
        #expect(play == second)
        play = history.undo(from: play)!
        #expect(play == first)
        #expect(!history.canUndo)
        play = history.redo(from: play)!
        play = history.redo(from: play)!
        #expect(play == third)
    }
}

struct SampleTests {
    @Test(arguments: Sample.allCases)
    func theSampleEndsWithAnOpenFinisher(_ sample: Sample) {
        let rehearsal = Rehearsal(sample.play)
        let end = rehearsal.frame(at: rehearsal.duration)
        let finisher = end.holder!
        #expect(end.spots[finisher]!.distance(to: Court.hoop) < 2)
        let gap = rehearsal.nearestDefender(to: finisher, in: end)!.distance
        #expect(gap > 0.9 && gap < 4, "gap \(gap)")
        #expect(rehearsal.duration > 1.5 && rehearsal.duration < 8, "duration \(rehearsal.duration)")
    }
}

struct StoreTests {
    private func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/plays.json")
    }

    @Test func playsSurviveARelaunch() {
        let url = temporaryURL()
        let store = PlayStore(url: url)
        #expect(store.plays.count == Sample.allCases.count)
        let play = Formation.fiveOnFive.play(named: "暂停战术")
        store.add(play)
        store.duplicate(play.id, named: "Copy")
        #expect(PlayStore(url: url).plays.count == Sample.allCases.count + 2)
        #expect(PlayStore(url: url).play(play.id)?.players == play.players)
    }

    @Test func deletedPlaysStayAwayUntilAskedFor() {
        let url = temporaryURL()
        let store = PlayStore(url: url)
        store.deleteAll()
        let next = PlayStore(url: url)
        #expect(next.plays.isEmpty)
        next.addMissingSamples()
        next.addMissingSamples()
        #expect(next.plays.count == Sample.allCases.count)
    }

    @Test func anUnreadableFileIsKept() throws {
        let url = temporaryURL()
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        let store = PlayStore(url: url)
        #expect(store.plays.isEmpty)
        store.add(Formation.empty.play(named: "New"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 2)
    }
}
