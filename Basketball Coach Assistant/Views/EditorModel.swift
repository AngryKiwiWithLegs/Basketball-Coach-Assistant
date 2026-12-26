import SwiftUI

enum Tool: String, CaseIterable, Identifiable {
    case position, run, screen, pass

    var id: String { rawValue }
}

/// Everything the editor knows: the play, the step being drawn, and the rehearsal.
@MainActor
@Observable
final class EditorModel {
    /// Something the coach should know about what just happened.
    enum Notice: Equatable {
        case passesRemoved(Int)
        case startsOnlyInFirstStep
        case ballIsWith(Int)
        case noScreenWithBall
        case nobodyThere
    }

    private(set) var play: Play
    private(set) var history = History<Play>()
    private(set) var rehearsal: Rehearsal
    private(set) var step = 0
    var tool = Tool.run
    var selected: UUID?
    var notice: Notice?

    // Rehearsal
    private(set) var isRehearsing = false
    var isPlaying = false
    var time = 0.0
    var rate = 1.0

    // Drawing
    private(set) var draft: [Spot] = []
    private var dragged: UUID?
    private var grabOffset = Spot(0, 0)
    private var hasMoved = false
    private var isTouching = false
    private var beforeChange: Play?

    @ObservationIgnored private let store: PlayStore

    init(play: Play, store: PlayStore) {
        self.play = play
        self.store = store
        rehearsal = Rehearsal(play)
        if play.steps.allSatisfy(\.actions.isEmpty) { tool = .position }
    }

    // MARK: Changing the play

    func change(_ edit: (inout Play) -> Int) {
        commit()
        let old = play
        let dropped = edit(&play)
        history.record(old, replacedBy: play)
        settle()
        notice = dropped > 0 ? .passesRemoved(dropped) : nil
    }

    /// A change that goes on while the finger is down. `commit` turns it into one undo step.
    func changeLive(_ edit: (inout Play) -> Void) {
        if beforeChange == nil { beforeChange = play }
        edit(&play)
        rehearsal = Rehearsal(play)
        time = min(time, rehearsal.duration)
    }

    func commit() {
        guard let old = beforeChange else { return }
        beforeChange = nil
        history.record(old, replacedBy: play)
        settle()
    }

    func undo() {
        commit()
        if let earlier = history.undo(from: play) { play = earlier }
        notice = nil
        settle()
    }

    func redo() {
        commit()
        if let later = history.redo(from: play) { play = later }
        notice = nil
        settle()
    }

    private func settle() {
        rehearsal = Rehearsal(play)
        step = min(step, play.steps.count - 1)
        time = min(time, rehearsal.duration)
        if let id = selected, play.player(id) == nil { selected = nil }
        store.update(play)
    }

    // MARK: Steps

    func select(step: Int) {
        guard play.steps.indices.contains(step) else { return }
        self.step = step
        notice = nil
    }

    func addStep() {
        let current = step
        change { $0.addStep(after: current); return 0 }
        if play.steps.count > current + 1 { step = current + 1 }
        if tool == .position { tool = .run }
    }

    func removeStep(_ index: Int) {
        change { $0.removeStep(index) }
    }

    // MARK: Rehearsing

    func rehearse() {
        commit()
        notice = nil
        time = 0
        isRehearsing = true
        isPlaying = rehearsal.duration > 0
    }

    func backToDrawing() {
        commit()
        isPlaying = false
        step = min(frame.step, play.steps.count - 1)
        isRehearsing = false
    }

    func togglePlaying() {
        if !isPlaying, time >= rehearsal.duration { time = 0 }
        isPlaying.toggle()
    }

    /// Moves the clock on while playing. Ends with the view that calls it.
    func runClock() async {
        var last = ContinuousClock.now
        while isPlaying, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(16))
            let now = ContinuousClock.now
            let passed = Double((now - last) / .milliseconds(1)) / 1000
            last = now
            guard isPlaying else { return }
            time = min(time + passed * rate, rehearsal.duration)
            if time >= rehearsal.duration { isPlaying = false }
        }
    }

    var frame: Rehearsal.Frame {
        rehearsal.frame(at: time)
    }

    /// Where everyone is right now, in whichever mode.
    var spots: [UUID: Spot] {
        isRehearsing ? frame.spots : play.spots(before: step)
    }

    // MARK: Touch

    /// One gesture covers the whole court and works out what was meant, so nothing lies on top of the players.
    func touchMoved(from start: CGPoint, to point: CGPoint, scale: CourtScale) {
        if !isTouching {
            isTouching = true
            hasMoved = false
            dragged = player(near: start, scale: scale)
            if let dragged, let spot = spots[dragged] {
                let touch = scale.spot(start)
                grabOffset = Spot(spot.x - touch.x, spot.y - touch.y)
            }
        }
        if !hasMoved {
            guard hypot(point.x - start.x, point.y - start.y) > 8 else { return }
            hasMoved = true
            notice = nil
        }
        guard !isRehearsing, let dragged else { return }
        let touch = scale.spot(point)
        switch tool {
        case .position:
            guard step == 0 else { return }
            let target = Spot(touch.x + grabOffset.x, touch.y + grabOffset.y)
            changeLive { $0.moveStart(of: dragged, to: target) }
        case .run, .screen:
            if draft.isEmpty, let spot = spots[dragged] { draft = [spot] }
            let spot = Spot(touch.x + grabOffset.x, touch.y + grabOffset.y).insideCourt
            if let last = draft.last, last.distance(to: spot) > 0.1 { draft.append(spot) }
        case .pass:
            guard dragged == play.holder(before: step), let from = passStart else { return }
            draft = [from, touch]
        }
    }

    func touchEnded(at point: CGPoint, scale: CourtScale) {
        defer {
            isTouching = false
            dragged = nil
            draft = []
        }
        guard hasMoved else {
            tapped(dragged)
            return
        }
        guard !isRehearsing, let dragged else { return }
        let step = step
        switch tool {
        case .position:
            if step == 0 { commit() } else { notice = .startsOnlyInFirstStep }
        case .run, .screen:
            guard let path = Trail.smoothed(draft) else { return }
            let kind: Action.Kind = tool == .screen ? .screen : .run
            change { $0.setMove(kind, of: dragged, along: path, in: step) }
            selected = dragged
            if kind == .screen, notice == nil, play.isDribble(dragged, in: step) { notice = .noScreenWithBall }
        case .pass:
            guard dragged == play.holder(before: step) else {
                noteWhoHasTheBall()
                return
            }
            guard let receiver = receiver(near: point, scale: scale) else {
                notice = .nobodyThere
                return
            }
            change { $0.setPass(to: receiver, in: step) }
        }
    }

    func touchCancelled() {
        guard isTouching else { return }
        isTouching = false
        dragged = nil
        draft = []
        commit()
    }

    func tapped(_ id: UUID?) {
        if !isRehearsing, tool == .pass, let id, play.player(id)?.team == .offense {
            if id != play.holder(before: step) {
                let step = step
                change { $0.setPass(to: id, in: step) }
                return
            }
        }
        notice = nil
        selected = selected == id ? nil : id
    }

    var draftLine: CourtDrawing.Line? {
        guard draft.count >= 2, let dragged, let team = play.player(dragged)?.team else { return nil }
        let style: LineStyle = switch tool {
        case .pass: .pass
        case .screen where !play.isDribble(dragged, in: step): .screen
        default: play.isDribble(dragged, in: step) ? .dribble : .run
        }
        return CourtDrawing.Line(style: style, spots: draft, team: team)
    }

    /// A pass leaves from the end of the passer's run when that run was drawn first.
    private var passStart: Spot? {
        guard let holder = play.holder(before: step) else { return nil }
        if play.isDribble(holder, in: step), let end = play.steps[step].move(of: holder)?.path.last { return end }
        return spots[holder]
    }

    private func noteWhoHasTheBall() {
        if let holder = play.holder(before: step), let number = play.player(holder)?.number {
            notice = .ballIsWith(number)
        }
    }

    private func player(near point: CGPoint, scale: CourtScale) -> UUID? {
        nearest(to: point, among: play.players, at: spots, within: max(26, scale.length(0.9)), scale: scale)
    }

    /// A receiver can be picked where they stand or where their run ends.
    private func receiver(near point: CGPoint, scale: CourtScale) -> UUID? {
        let holder = play.holder(before: step)
        let attackers = play.players(.offense).filter { $0.id != holder }
        let reach = max(34, scale.length(1.2))
        return nearest(to: point, among: attackers, at: play.spots(before: step + 1), within: reach, scale: scale)
            ?? nearest(to: point, among: attackers, at: spots, within: reach, scale: scale)
    }

    private func nearest(to point: CGPoint, among players: [Player], at spots: [UUID: Spot],
                         within reach: Double, scale: CourtScale) -> UUID? {
        players
            .compactMap { player -> (UUID, Double)? in
                guard let spot = spots[player.id] else { return nil }
                let place = scale.point(spot)
                return (player.id, hypot(place.x - point.x, place.y - point.y))
            }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }?.0
    }
}
