import SwiftUI

/// Play, scrub, slow down, and change a player's speed while watching what it does.
struct RehearsalControls: View {
    @Environment(\.locale) private var locale
    @Bindable var model: EditorModel
    let name: (Player) -> String

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Slider(value: $model.time, in: 0...max(model.rehearsal.duration, 0.01)) { editing in
                    if editing { model.isPlaying = false }
                }
                .accessibilityLabel(locale.text("Time"))
                .accessibilityIdentifier("time")
                HStack {
                    Text(verbatim: locale.text("Step \(model.frame.step + 1)"))
                    Spacer()
                    Text(verbatim: "\(String(format: "%.1f", model.time)) / " + locale.text("\(String(format: "%.1f", model.rehearsal.duration)) s"))
                        .monospacedDigit()
                        .accessibilityIdentifier("clock")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            HStack {
                Button(locale.text("Start Over"), systemImage: "backward.end.fill") {
                    model.time = 0
                    model.isPlaying = true
                }
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(minWidth: 60, minHeight: 44, alignment: .leading)
                .accessibilityIdentifier("startOver")
                Spacer()
                Button(model.isPlaying ? locale.text("Pause") : locale.text("Play"),
                       systemImage: model.isPlaying ? "pause.circle.fill" : "play.circle.fill") { model.togglePlaying() }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 48))
                    .accessibilityIdentifier("playPause")
                Spacer()
                Menu {
                    Picker(locale.text("Playback Speed"), selection: $model.rate) {
                        Text(verbatim: "1×").tag(1.0)
                        Text(verbatim: "½×").tag(0.5)
                        Text(verbatim: "¼×").tag(0.25)
                    }
                } label: {
                    Text(verbatim: model.rate == 1 ? "1×" : model.rate == 0.5 ? "½×" : "¼×")
                        .font(.title3.weight(.semibold))
                        .frame(minWidth: 60, minHeight: 44, alignment: .trailing)
                }
                .accessibilityLabel(locale.text("Playback Speed"))
                .accessibilityIdentifier("rate")
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let id = model.selected, let player = model.play.player(id) {
                        SpeedControl(model: model, player: player, name: name(player))
                    } else {
                        Text(verbatim: locale.text("Tap a player to change their speed and see what it does."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    arrivals
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)

            Button { model.backToDrawing() } label: {
                Text(verbatim: locale.text("Back to Drawing"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("backToDrawing")
        }
    }

    /// Who gets there first in the current step.
    @ViewBuilder
    private var arrivals: some View {
        let stage = model.rehearsal.stages[model.frame.step]
        let runners = model.play.players
            .compactMap { player in stage.arrival(of: player.id).map { (player: player, time: $0) } }
            .sorted { $0.time < $1.time }
        if !runners.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: locale.text("Arrival in This Step"))
                    .font(.headline)
                ForEach(runners, id: \.player.id) { runner in
                    HStack {
                        Text(verbatim: name(runner.player))
                            .foregroundStyle(runner.player.team.color)
                        Spacer()
                        Text(verbatim: locale.text("\(String(format: "%.1f", runner.time)) s"))
                            .monospacedDigit()
                            .accessibilityIdentifier("arrival-\(runner.player.team.rawValue)-\(runner.player.number)")
                    }
                }
            }
        }
    }
}

struct SpeedControl: View {
    @Environment(\.locale) private var locale
    @AppStorage(Settings.units) private var units = Units.regional
    let model: EditorModel
    let player: Player
    let name: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: name)
                    .font(.headline)
                    .foregroundStyle(player.team.color)
                Spacer()
                Text(verbatim: "\(pace) · \(units.speed(player.speed))")
                    .monospacedDigit()
                    .accessibilityIdentifier("speedValue")
            }
            Slider(value: Binding { player.speed } set: { speed in
                model.changeLive { $0.setSpeed(of: player.id, to: speed) }
            }, in: Player.speeds, step: 0.5) {
                Text(verbatim: locale.text("Speed"))
            } onEditingChanged: { editing in
                if !editing { model.commit() }
            }
            .accessibilityIdentifier("speed")
        }
    }

    private var pace: String {
        switch player.speed {
        case ..<3.5: locale.text("Jog")
        case ..<5.5: locale.text("Steady")
        case ..<7: locale.text("Fast")
        default: locale.text("Sprint")
        }
    }
}
