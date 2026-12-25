import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(PlayStore.self) private var store
    @AppStorage(Settings.language) private var language = AppLanguage.device
    @AppStorage(Settings.appearance) private var appearance = Appearance.system
    @AppStorage(Settings.units) private var units = Units.regional
    @AppStorage(Settings.gaps) private var gaps = GapDisplay.ball
    @AppStorage(Settings.keepAwake) private var keepAwake = true
    @State private var asksToDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent(locale.text("Language")) { LanguageSwitch(language: $language) }
                }

                Section {
                    Picker(locale.text("Appearance"), selection: $appearance) {
                        Text(verbatim: locale.text("System")).tag(Appearance.system)
                        Text(verbatim: locale.text("Light")).tag(Appearance.light)
                        Text(verbatim: locale.text("Dark")).tag(Appearance.dark)
                    }
                    .accessibilityIdentifier("appearance")
                }

                Section {
                    Picker(locale.text("Units"), selection: $units) {
                        Text(verbatim: locale.text("Metres")).tag(Units.metres)
                        Text(verbatim: locale.text("Feet")).tag(Units.feet)
                    }
                    .accessibilityIdentifier("units")
                    Picker(locale.text("Show Distance"), selection: $gaps) {
                        Text(verbatim: locale.text("Ball Handler")).tag(GapDisplay.ball)
                        Text(verbatim: locale.text("All Attackers")).tag(GapDisplay.everyone)
                        Text(verbatim: locale.text("Off")).tag(GapDisplay.off)
                    }
                    .accessibilityIdentifier("gaps")
                } header: {
                    Text(verbatim: locale.text("Rehearsal"))
                } footer: {
                    Text(verbatim: locale.text("The distance is measured to the nearest defender during a rehearsal."))
                }

                Section {
                    Toggle(locale.text("Keep Screen On While Editing"), isOn: $keepAwake)
                }

                Section {
                    Button(locale.text("Restore Example Plays")) { store.addMissingSamples() }
                        .disabled(Set(store.plays.compactMap(\.sample)).count == Sample.allCases.count)
                        .accessibilityIdentifier("restore")
                    Button(locale.text("Delete All Plays"), role: .destructive) { asksToDelete = true }
                        .disabled(store.plays.isEmpty)
                        .accessibilityIdentifier("deleteAll")
                } header: {
                    Text(verbatim: locale.text("Plays"))
                } footer: {
                    Text(verbatim: locale.text("Plays are stored only on this device."))
                }

                Section {
                    NavigationLink(locale.text("Reading the Court")) { LegendView() }
                        .accessibilityIdentifier("legend")
                    NavigationLink { AboutView() } label: {
                        LabeledContent(locale.text("About"), value: AppInfo.version)
                    }
                    .accessibilityIdentifier("about")
                }
            }
            .pickerStyle(.menu)
            .navigationTitle(locale.text("Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(locale.text("Done")) { dismiss() }
                        .accessibilityIdentifier("done")
                }
            }
            .alert(locale.text("Delete all plays?"), isPresented: $asksToDelete) {
                Button(locale.text("Delete"), role: .destructive) { store.deleteAll() }
                Button(locale.text("Cancel"), role: .cancel) {}
            } message: {
                Text(verbatim: locale.text("This can't be undone."))
            }
        }
    }
}

/// A capsule with one language on each side, like a switch: the chosen side is lit, the other dim.
private struct LanguageSwitch: View {
    @Binding var language: AppLanguage

    var body: some View {
        HStack(spacing: 0) {
            side(.chinese, "中文")
            side(.english, "English")
        }
        .background(Color(.tertiarySystemFill), in: .capsule)
        .animation(.snappy(duration: 0.2), value: language)
    }

    private func side(_ choice: AppLanguage, _ title: String) -> some View {
        let isOn = language == choice
        return Button { language = choice } label: {
            Text(verbatim: title)
                .font(.subheadline.weight(isOn ? .semibold : .regular))
                .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                .frame(width: 76, height: 34)
                .background(isOn ? Color("Offense") : .clear, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("language-\(choice.rawValue)")
    }
}

/// What the lines mean, and what a rehearsal does and doesn't take into account.
struct LegendView: View {
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            Section(locale.text("Lines")) {
                row(.run, locale.text("Run"))
                row(.dribble, locale.text("Dribble"))
                row(.pass, locale.text("Pass"))
                row(.screen, locale.text("Screen"))
            }
            Section(locale.text("Order")) {
                Text(verbatim: locale.text("Everything in a step happens together. The next step starts when everyone has arrived."))
                Text(verbatim: locale.text("Draw the run first, then the pass: drive and kick. Draw the pass first, then the run: pass and cut."))
            }
            Section(locale.text("Rehearsal")) {
                Text(verbatim: locale.text("Players and distances are to scale on a FIBA half court. Everyone keeps the speed you set."))
                Text(verbatim: locale.text("Defenders do only what you draw. Players don't slow down when they meet a screen or each other."))
            }
        }
        .navigationTitle(locale.text("Reading the Court"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ style: LineStyle, _ title: String) -> some View {
        LabeledContent(title) {
            LineSample(style: style)
                .frame(width: 120, height: 28)
        }
    }
}

/// One line drawn exactly as on the court.
private struct LineSample: View {
    let style: LineStyle

    var body: some View {
        Canvas { context, size in
            // Six metres across.
            let scale = CourtScale(size: CGSize(width: size.width * Court.width / 6, height: 0))
            let y = size.height / 2 / scale.pointsPerMetre
            CourtDrawing.Line(style: style, spots: [Spot(-0.2, y), Spot(style == .pass ? 6.4 : 5.7, y)], team: .offense)
                .draw(in: context, scale)
        }
        .accessibilityHidden(true)
    }
}

struct AboutView: View {
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    Image("AppLogo")
                        .resizable()
                        .frame(width: 88, height: 88)
                        .clipShape(.rect(cornerRadius: 20))
                        .accessibilityHidden(true)
                    Text(verbatim: "Basketball Coach Assistant")
                        .font(.title2.bold())
                    Text(verbatim: locale.text("Version \(AppInfo.version) (\(AppInfo.build))"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("version")
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            Section {
                Link(destination: AppInfo.source) {
                    Label(locale.text("Source Code"), systemImage: "chevron.left.forwardslash.chevron.right")
                }
                Link(destination: AppInfo.issues) {
                    Label(locale.text("Report a Problem"), systemImage: "exclamationmark.bubble")
                }
                LabeledContent(locale.text("License"), value: "MIT")
            }

            Section(locale.text("Privacy")) {
                Text(verbatim: locale.text("No account, no network, no tracking. Your plays never leave this device."))
            }
        }
        .navigationTitle(locale.text("About"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum AppInfo {
    static let source = URL(string: "https://github.com/AngryKiwiWithLegs/Basketball-Coach-Assistant")!
    static let issues = source.appending(path: "issues")

    static var version: String { value(for: "CFBundleShortVersionString") }
    static var build: String { value(for: "CFBundleVersion") }

    private static func value(for key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "–"
    }
}
