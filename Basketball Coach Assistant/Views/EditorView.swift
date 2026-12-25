import SwiftUI

/// Draw a play step by step, then rehearse it in real time.
struct EditorView: View {
    @Environment(\.locale) private var locale
    @AppStorage(Settings.units) private var units = Units.regional
    @AppStorage(Settings.gaps) private var gaps = GapDisplay.ball
    @AppStorage(Settings.keepAwake) private var keepAwake = true
    @State private var model: EditorModel
    @State private var asksToClear = false
    @GestureState private var isTouching = false

    init(play: Play, store: PlayStore) {
        _model = State(initialValue: EditorModel(play: play, store: store))
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            if size.width > size.height {
                // The court takes the full height unless that leaves too little for the controls.
                let courtWidth = min(size.height * CourtScale.aspectRatio, size.width - 330)
                HStack(alignment: .top, spacing: 20) {
                    court.frame(width: courtWidth, height: courtWidth / CourtScale.aspectRatio)
                    controls.frame(maxWidth: 520)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let controlsHeight: Double = size.height > 1000 ? 390 : 310
                let courtWidth = min(size.width, (size.height - controlsHeight) * CourtScale.aspectRatio)
                VStack(spacing: 14) {
                    court.frame(width: courtWidth, height: courtWidth / CourtScale.aspectRatio)
                    controls.frame(maxWidth: 640)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .navigationTitle(model.play.title(in: locale))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !model.isRehearsing {
                    Button(locale.text("Undo"), systemImage: "arrow.uturn.backward") { model.undo() }
                        .disabled(!model.history.canUndo)
                        .accessibilityIdentifier("undo")
                    Button(locale.text("Redo"), systemImage: "arrow.uturn.forward") { model.redo() }
                        .disabled(!model.history.canRedo)
                        .accessibilityIdentifier("redo")
                    Menu(locale.text("More"), systemImage: "ellipsis.circle") {
                        Button(locale.text("Delete Step \(model.step + 1)"), systemImage: "minus.square") { model.removeStep(model.step) }
                            .disabled(model.play.steps.count == 1)
                        Button(locale.text("Clear All Lines"), systemImage: "eraser", role: .destructive) { asksToClear = true }
                    }
                    .accessibilityIdentifier("editorMore")
                }
            }
        }
        .confirmationDialog(locale.text("Clear all lines and steps?"), isPresented: $asksToClear, titleVisibility: .visible) {
            Button(locale.text("Clear"), role: .destructive) {
                model.change { $0.steps = [Step()]; return 0 }
            }
        }
        .task(id: model.isPlaying) { await model.runClock() }
        .onChange(of: isTouching) { if !isTouching { model.touchCancelled() } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = keepAwake }
        .onDisappear {
            model.commit()
            model.isPlaying = false
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    // MARK: Court

    private var court: some View {
        let frame = model.frame
        let spots = model.spots
        let holder = model.play.holder(before: model.step)
        var lines = model.play.lines(in: model.isRehearsing ? frame.step : model.step, faint: model.isRehearsing)
        if let draft = model.draftLine { lines.append(draft) }
        return CourtDrawing(
            players: model.play.players,
            spots: spots,
            ball: model.isRehearsing ? frame.ball : holder.flatMap { spots[$0] },
            ballIsHeld: !model.isRehearsing || frame.holder != nil,
            lines: lines,
            gaps: model.isRehearsing ? visibleGaps(frame) : [],
            selected: model.selected
        )
        .clipShape(.rect(cornerRadius: 12))
        .overlay {
            GeometryReader { geometry in
                let scale = CourtScale(size: geometry.size)
                Color.clear
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isTouching) { _, state, _ in state = true }
                            .onChanged { model.touchMoved(from: $0.startLocation, to: $0.location, scale: scale) }
                            .onEnded { model.touchEnded(at: $0.location, scale: scale) }
                    )
                    .accessibilityHidden(true)
                ForEach(model.play.players) { player in
                    if let spot = spots[player.id] {
                        // Only for VoiceOver and tests: touches go to the court above.
                        Color.clear
                            .frame(width: 44, height: 44)
                            .accessibilityElement()
                            .accessibilityLabel(name(player))
                            .accessibilityValue(model.selected == player.id ? locale.text("Selected") : "")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { model.tapped(player.id) }
                            .accessibilityIdentifier("\(player.team.rawValue)-\(player.number)")
                            .position(scale.point(spot))
                            .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    private func visibleGaps(_ frame: Rehearsal.Frame) -> [CourtDrawing.Gap] {
        var attackers: [UUID] = switch gaps {
        case .ball: frame.ballIsFor.map { [$0] } ?? []
        case .everyone: model.play.players(.offense).map(\.id)
        case .off: []
        }
        if gaps != .off, let selected = model.selected, model.play.player(selected)?.team == .offense, !attackers.contains(selected) {
            attackers.append(selected)
        }
        return attackers.compactMap { id in
            guard let spot = frame.spots[id], let nearest = model.rehearsal.nearestDefender(to: id, in: frame),
                  let other = frame.spots[nearest.id] else { return nil }
            return CourtDrawing.Gap(attacker: spot, defender: other, label: units.distance(nearest.distance))
        }
    }

    // MARK: Controls

    @ViewBuilder
    private var controls: some View {
        if model.isRehearsing {
            RehearsalControls(model: model, name: name)
        } else {
            drawingControls
        }
    }

    private var drawingControls: some View {
        VStack(spacing: 14) {
            stepBar
            Picker(locale.text("Tool"), selection: $model.tool) {
                Text(verbatim: locale.text("Place")).tag(Tool.position)
                Text(verbatim: locale.text("Run")).tag(Tool.run)
                Text(verbatim: locale.text("Screen")).tag(Tool.screen)
                Text(verbatim: locale.text("Pass")).tag(Tool.pass)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("tool")
            .onChange(of: model.tool) { model.notice = nil }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(verbatim: noticeText ?? hint)
                        .font(.subheadline)
                        .foregroundStyle(noticeText == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hint")
                    if let id = model.selected, let player = model.play.player(id) {
                        playerControls(player)
                    } else if model.tool == .position {
                        addButtons
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)

            Button { model.rehearse() } label: {
                Label(locale.text("Rehearse"), systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(model.rehearsal.duration == 0)
            .accessibilityIdentifier("rehearse")
        }
    }

    private var stepBar: some View {
        HStack(spacing: 12) {
            Text(verbatim: locale.text("Step"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Array(model.play.steps.enumerated()), id: \.element.id) { index, step in
                            let isCurrent = index == model.step
                            Button { model.select(step: index) } label: {
                                Text(verbatim: "\(index + 1)")
                                    .font(.body.weight(isCurrent ? .bold : .regular))
                                    .monospacedDigit()
                                    .frame(minWidth: 40, minHeight: 36)
                                    .foregroundStyle(isCurrent ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(.primary))
                                    .background(isCurrent ? AnyShapeStyle(.primary) : AnyShapeStyle(.quaternary), in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(locale.text("Step \(index + 1)"))
                            .accessibilityAddTraits(isCurrent ? .isSelected : [])
                            .accessibilityIdentifier("step-\(index + 1)")
                            .id(step.id)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: model.step) { withAnimation { reader.scrollTo(model.play.steps[model.step].id) } }
            }
            Button(locale.text("Add Step"), systemImage: "plus") { model.addStep() }
                .labelStyle(.iconOnly)
                .font(.title3)
                .frame(minWidth: 40, minHeight: 36)
                .disabled(model.play.steps.count >= Play.maxSteps)
                .accessibilityIdentifier("addStep")
        }
    }

    private var addButtons: some View {
        HStack(spacing: 24) {
            addButton(.offense, locale.text("Add Offense"))
            addButton(.defense, locale.text("Add Defense"))
        }
    }

    private func addButton(_ team: Team, _ title: String) -> some View {
        Button(title, systemImage: "plus") {
            model.change { $0.addPlayer(team); return 0 }
        }
        .tint(team.color)
        .disabled(model.play.players(team).count >= Play.playersPerTeam)
        .accessibilityIdentifier("add-\(team.rawValue)")
    }

    private func playerControls(_ player: Player) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SpeedControl(model: model, player: player, name: name(player))
            ForEach(model.play.steps[model.step].actions.filter { $0.player == player.id }) { action in
                HStack {
                    Label(name(action), systemImage: symbol(action))
                    Spacer()
                    Button(locale.text("Delete"), role: .destructive) {
                        let step = model.step
                        model.change { $0.removeAction(action.id, in: step) }
                    }
                    .accessibilityIdentifier("delete-\(action.kind.rawValue)")
                }
            }
            if model.tool == .position {
                HStack(spacing: 24) {
                    if player.team == .offense, model.play.ballHolder != player.id {
                        Button(locale.text("Start with Ball"), systemImage: "basketball") {
                            model.change { $0.giveBall(to: player.id) }
                        }
                        .accessibilityIdentifier("giveBall")
                    }
                    Button(locale.text("Remove Player"), systemImage: "person.badge.minus", role: .destructive) {
                        model.change { $0.removePlayer(player.id); return 0 }
                    }
                    .accessibilityIdentifier("removePlayer")
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
        }
    }

    // MARK: Words

    private func name(_ player: Player) -> String {
        player.team == .offense ? locale.text("Offense \(player.number)") : locale.text("Defense \(player.number)")
    }

    private func name(_ action: Action) -> String {
        switch action.kind {
        case .run:
            return model.play.isDribble(action.player, in: model.step) ? locale.text("Dribble") : locale.text("Run")
        case .screen:
            return locale.text("Screen")
        case .pass:
            let number = action.target.flatMap { model.play.player($0)?.number } ?? 0
            return locale.text("Pass to \(number)")
        }
    }

    private func symbol(_ action: Action) -> String {
        switch action.kind {
        case .run: "figure.run"
        case .screen: "figure.stand"
        case .pass: "basketball"
        }
    }

    private var hint: String {
        switch model.tool {
        case .position:
            model.step == 0 ? locale.text("Drag players to where they start.")
                : locale.text("Players start where the last step left them.")
        case .run: locale.text("Drag from a player to draw a run.")
        case .screen: locale.text("Drag from a player to where they set the screen.")
        case .pass: locale.text("Tap the teammate who gets the ball.")
        }
    }

    private var noticeText: String? {
        switch model.notice {
        case nil: nil
        case .passesRemoved(let count): locale.text("Passes removed because the ball is elsewhere now: \(count)")
        case .startsOnlyInFirstStep: locale.text("Starting places can only be changed in step 1.")
        case .ballIsWith(let number): locale.text("Offense \(number) has the ball.")
        case .noScreenWithBall: locale.text("The ball handler can't screen, so this is a dribble.")
        case .nobodyThere: locale.text("Nobody there to catch it. End the pass at a teammate.")
        }
    }
}
