import SwiftUI

extension Team {
    var color: Color {
        switch self {
        case .offense: Color("Offense")
        case .defense: Color("Defense")
        }
    }
}

/// Turns metres on the court into points on screen, and back.
struct CourtScale {
    let size: CGSize

    static let aspectRatio = Court.width / Court.depth

    var pointsPerMetre: Double { size.width / Court.width }

    func point(_ spot: Spot) -> CGPoint {
        CGPoint(x: spot.x * pointsPerMetre, y: spot.y * pointsPerMetre)
    }

    func spot(_ point: CGPoint) -> Spot {
        Spot(point.x / pointsPerMetre, point.y / pointsPerMetre)
    }

    func length(_ metres: Double) -> Double { metres * pointsPerMetre }
}

/// What a line on the court means, drawn the way coaching manuals do.
enum LineStyle {
    case run, dribble, screen, pass
}

/// The half court with its lines, players and ball, all drawn to scale.
struct CourtDrawing: View {
    struct Line {
        var style: LineStyle
        var spots: [Spot]
        var team: Team
        var isFaint = false
    }

    struct Gap {
        var attacker: Spot
        var defender: Spot
        var label: String
    }

    var players: [Player] = []
    var spots: [UUID: Spot] = [:]
    var ball: Spot?
    /// Whether the ball is in someone's hands and drawn beside them.
    var ballIsHeld = false
    var lines: [Line] = []
    var gaps: [Gap] = []
    var selected: UUID?

    static let playerRadius = 0.58

    var body: some View {
        Canvas { context, size in
            let scale = CourtScale(size: size)
            drawFloor(context, scale)
            for line in lines { line.draw(in: context, scale) }
            for gap in gaps { drawGapLine(gap, context, scale) }
            for player in players where player.team == .defense { draw(player, context, scale) }
            for player in players where player.team == .offense { draw(player, context, scale) }
            drawBall(context, scale)
            for gap in gaps { drawGapLabel(gap, context, scale) }
        }
        .aspectRatio(CourtScale.aspectRatio, contentMode: .fit)
        .accessibilityHidden(true)
    }

    // MARK: Floor

    private func drawFloor(_ context: GraphicsContext, _ scale: CourtScale) {
        let bounds = CGRect(origin: .zero, size: scale.size)
        context.fill(Path(bounds), with: .color(Color("Floor")))

        let paint = CGRect(x: scale.length(Court.hoop.x - Court.paintWidth / 2), y: 0,
                           width: scale.length(Court.paintWidth), height: scale.length(Court.paintDepth))
        context.fill(Path(paint), with: .color(Color("Paint")))

        var lines = Path()
        lines.addRect(paint)
        // Free-throw circle: the half outside the paint.
        lines.addPath(arc(Spot(Court.hoop.x, Court.paintDepth), Court.circleRadius, 0, 180, scale))
        // Centre circle: the half on this side.
        lines.addPath(arc(Spot(Court.hoop.x, Court.depth), Court.circleRadius, 180, 360, scale))
        lines.addPath(arc(Court.hoop, Court.noChargeRadius, 0, 180, scale))

        let cornerY = Court.threePointCornerY
        let angle = atan2(cornerY - Court.hoop.y, Court.hoop.x - Court.threePointInset) * 180 / .pi
        lines.move(to: scale.point(Spot(Court.width - Court.threePointInset, 0)))
        lines.addLine(to: scale.point(Spot(Court.width - Court.threePointInset, cornerY)))
        lines.addArc(center: scale.point(Court.hoop), radius: scale.length(Court.threePointRadius),
                     startAngle: .degrees(angle), endAngle: .degrees(180 - angle), clockwise: false)
        lines.addLine(to: scale.point(Spot(Court.threePointInset, 0)))

        let width = max(1, scale.length(0.05))
        context.stroke(lines, with: .color(Color("CourtLine")), lineWidth: width)
        context.stroke(Path(bounds.insetBy(dx: width, dy: width)), with: .color(Color("CourtLine")), lineWidth: width * 2)

        var board = Path()
        board.move(to: scale.point(Spot(Court.hoop.x - Court.backboardWidth / 2, Court.backboardY)))
        board.addLine(to: scale.point(Spot(Court.hoop.x + Court.backboardWidth / 2, Court.backboardY)))
        context.stroke(board, with: .color(.primary), lineWidth: width * 1.8)
        context.stroke(arc(Court.hoop, Court.hoopRadius, 0, 360, scale), with: .color(Color("Ball")), lineWidth: width * 1.8)
    }

    private func arc(_ center: Spot, _ radius: Double, _ from: Double, _ to: Double, _ scale: CourtScale) -> Path {
        var path = Path()
        // Without this the arc is joined to whatever was drawn before it.
        path.move(to: scale.point(Spot(center.x + cos(from * .pi / 180) * radius, center.y + sin(from * .pi / 180) * radius)))
        path.addArc(center: scale.point(center), radius: scale.length(radius),
                    startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false)
        return path
    }

    // MARK: Players and ball

    /// Attackers are circles with a number, defenders squares with an X, so colour is never the only difference.
    private func draw(_ player: Player, _ context: GraphicsContext, _ scale: CourtScale) {
        guard let spot = spots[player.id] else { return }
        let center = scale.point(spot)
        let radius = scale.length(Self.playerRadius)
        func marker(_ radius: Double) -> Path {
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            return player.team == .offense ? Path(ellipseIn: rect) : Path(roundedRect: rect.insetBy(dx: radius * 0.08, dy: radius * 0.08), cornerRadius: radius * 0.4)
        }
        if selected == player.id {
            context.stroke(marker(radius * 1.32), with: .color(.primary), lineWidth: max(2, radius * 0.16))
        }
        context.fill(marker(radius), with: .color(player.team.color))
        context.stroke(marker(radius), with: .color(.white.opacity(0.9)), lineWidth: max(1, radius * 0.09))
        let label = player.team == .offense ? "\(player.number)" : "X\(player.number)"
        context.draw(Text(verbatim: label).font(.system(size: radius * 1.05, weight: .bold, design: .rounded)).foregroundStyle(.white),
                     at: center)
    }

    private func drawBall(_ context: GraphicsContext, _ scale: CourtScale) {
        guard var ball else { return }
        if ballIsHeld { ball = Spot(ball.x + 0.5, ball.y + 0.42) }
        let center = scale.point(ball)
        let radius = scale.length(0.27)
        let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        context.fill(circle, with: .color(Color("Ball")))
        context.stroke(circle, with: .color(.white), lineWidth: max(1, radius * 0.22))
    }

    // MARK: Gaps

    private func drawGapLine(_ gap: Gap, _ context: GraphicsContext, _ scale: CourtScale) {
        var path = Path()
        path.move(to: scale.point(gap.attacker))
        path.addLine(to: scale.point(gap.defender))
        context.stroke(path, with: .color(.primary.opacity(0.75)), lineWidth: max(1.5, scale.length(0.06)))
    }

    private func drawGapLabel(_ gap: Gap, _ context: GraphicsContext, _ scale: CourtScale) {
        // On the far side from the defender, so it covers neither of them.
        let away = max(gap.attacker.distance(to: gap.defender), 0.01)
        let dx = (gap.attacker.x - gap.defender.x) / away, dy = (gap.attacker.y - gap.defender.y) / away
        let text = context.resolve(Text(verbatim: gap.label)
            .font(.system(size: max(12, scale.length(0.5)), weight: .semibold, design: .rounded))
            .foregroundStyle(Color(.systemBackground)))
        let size = text.measure(in: scale.size)
        let box = CGSize(width: size.width + 12, height: size.height + 4)
        var center = scale.point(gap.attacker)
        center.x += dx * (scale.length(0.85) + box.width / 2)
        center.y += dy * (scale.length(0.85) + box.height / 2)
        center.x = min(max(center.x, box.width / 2 + 2), scale.size.width - box.width / 2 - 2)
        center.y = min(max(center.y, box.height / 2 + 2), scale.size.height - box.height / 2 - 2)
        let rect = CGRect(x: center.x - box.width / 2, y: center.y - box.height / 2, width: box.width, height: box.height)
        context.fill(Path(roundedRect: rect, cornerRadius: box.height / 2), with: .color(.primary))
        context.draw(text, at: center)
    }
}

extension CourtDrawing.Line {
    func draw(in context: GraphicsContext, _ scale: CourtScale) {
        let trail = Trail(spots)
        // Lines start at the edge of the marker and passes stop short of the receiver.
        let start = min(CourtDrawing.playerRadius, trail.length / 3)
        let end = style == .pass ? max(start, trail.length - CourtDrawing.playerRadius * 1.3) : trail.length
        guard end - start > 0.05 else { return }

        let width = max(1.5, scale.length(0.09))
        let color = style == .pass ? Color.primary : team.color
        var context = context
        context.opacity = isFaint ? 0.35 : 1

        let tip = trail.spot(at: end)
        let back = trail.spot(at: max(start, end - 0.5))
        let angle = atan2(tip.y - back.y, tip.x - back.x)

        var path = Path()
        path.move(to: scale.point(trail.spot(at: start)))
        let pieces = max(1, Int((end - start) / 0.22))
        for piece in 1...pieces {
            let at = start + (end - start) * Double(piece) / Double(pieces)
            var spot = trail.spot(at: at)
            if style == .dribble, at < end - 0.45 {
                let ahead = trail.spot(at: at + 0.1), behind = trail.spot(at: at - 0.1)
                let side = atan2(ahead.y - behind.y, ahead.x - behind.x) + .pi / 2
                let offset = piece.isMultiple(of: 2) ? 0.2 : -0.2
                spot = Spot(spot.x + cos(side) * offset, spot.y + sin(side) * offset)
            }
            path.addLine(to: scale.point(spot))
        }
        let dash: [CGFloat] = style == .pass ? [scale.length(0.32), scale.length(0.24)] : []
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: width, lineCap: dash.isEmpty ? .round : .butt, lineJoin: .round, dash: dash))

        var head = Path()
        if style == .screen {
            for side in [-1.0, 1.0] {
                head.move(to: scale.point(tip))
                head.addLine(to: scale.point(Spot(tip.x + cos(angle + side * .pi / 2) * 0.6, tip.y + sin(angle + side * .pi / 2) * 0.6)))
            }
        } else {
            for side in [-1.0, 1.0] {
                head.move(to: scale.point(tip))
                head.addLine(to: scale.point(Spot(tip.x - cos(angle + side * 0.5) * 0.5, tip.y - sin(angle + side * 0.5) * 0.5)))
            }
        }
        context.stroke(head, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

extension Play {
    /// The lines of one step.
    func lines(in step: Int, faint: Bool = false) -> [CourtDrawing.Line] {
        guard steps.indices.contains(step) else { return [] }
        let spots = spots(before: step)
        var ends = spots
        for action in steps[step].actions where action.isMove { ends[action.player] = action.path.last }
        return steps[step].actions.compactMap { action in
            guard let player = player(action.player) else { return nil }
            switch action.kind {
            case .pass:
                guard let target = action.target, let to = ends[target],
                      let from = steps[step].passesBeforeMoving(player.id) ? spots[player.id] : ends[player.id] else { return nil }
                return CourtDrawing.Line(style: .pass, spots: [from, to], team: player.team, isFaint: faint)
            case .screen:
                return CourtDrawing.Line(style: .screen, spots: action.path, team: player.team, isFaint: faint)
            case .run:
                return CourtDrawing.Line(style: isDribble(player.id, in: step) ? .dribble : .run,
                                         spots: action.path, team: player.team, isFaint: faint)
            }
        }
    }
}
