import SwiftUI

extension Play {
    func title(in locale: Locale) -> String {
        guard let sample else { return name }
        return switch sample {
        case .pickAndRoll: locale.text("Pick and Roll")
        case .giveAndGo: locale.text("Give and Go")
        case .backdoor: locale.text("Backdoor Cut")
        }
    }
}

struct PlayListView: View {
    @Environment(PlayStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.horizontalSizeClass) private var width
    @State private var path: [UUID] = []
    @State private var showsSettings = false
    @State private var renaming: Play?
    @State private var newName = ""
    @State private var deleting: Play?

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: width == .regular ? 230 : 158), spacing: 16, alignment: .top)], spacing: 22) {
                    ForEach(store.recentFirst) { play in
                        card(play)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .overlay {
                if store.plays.isEmpty {
                    ContentUnavailableView(locale.text("No Plays"), systemImage: "sportscourt",
                                           description: Text(verbatim: locale.text("Tap + to draw one.")))
                }
            }
            .navigationTitle(locale.text("Plays"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(locale.text("Settings"), systemImage: "gearshape") { showsSettings = true }
                        .accessibilityIdentifier("settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu(locale.text("New Play"), systemImage: "plus") {
                        Button(locale.text("5 on 5")) { create(.fiveOnFive) }
                        Button(locale.text("3 on 3")) { create(.threeOnThree) }
                        Button(locale.text("Empty Court")) { create(.empty) }
                    }
                    .accessibilityIdentifier("newPlay")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let play = store.play(id) {
                    EditorView(play: play, store: store)
                }
            }
        }
        .sheet(isPresented: $showsSettings) { SettingsView() }
        .alert(locale.text("Rename Play"), isPresented: renameIsShown) {
            TextField(locale.text("Name"), text: $newName)
            Button(locale.text("Cancel"), role: .cancel) {}
            Button(locale.text("Save")) { rename() }
        }
        .alert(locale.text("Delete this play?"), isPresented: deleteIsShown) {
            Button(locale.text("Cancel"), role: .cancel) {}
            Button(locale.text("Delete"), role: .destructive) {
                if let deleting { store.delete(deleting.id) }
            }
        } message: {
            Text(verbatim: locale.text("This can't be undone."))
        }
        .alert(locale.text("The play couldn't be saved"), isPresented: $store.saveFailed) {
            Button(locale.text("OK"), role: .cancel) {}
        } message: {
            Text(verbatim: locale.text("Check that the device has free space."))
        }
    }

    private func card(_ play: Play) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { path.append(play.id) } label: {
                CourtDrawing(players: play.players, spots: play.spots(before: 0),
                             ball: play.ballHolder.flatMap { play.player($0)?.start }, ballIsHeld: true,
                             lines: play.lines(in: 0))
                    .clipShape(.rect(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(play.title(in: locale))
            .accessibilityIdentifier("play-\(play.sample?.rawValue ?? play.name)")

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: play.title(in: locale))
                        .font(.headline)
                        .lineLimit(1)
                    Text(verbatim: details(play))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Menu {
                    Button(locale.text("Rename"), systemImage: "pencil") {
                        newName = play.title(in: locale)
                        renaming = play
                    }
                    Button(locale.text("Duplicate"), systemImage: "plus.square.on.square") {
                        store.duplicate(play.id, named: locale.text("\(play.title(in: locale)) copy"))
                    }
                    Button(locale.text("Delete"), systemImage: "trash", role: .destructive) { deleting = play }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .frame(width: 36, height: 36, alignment: .topTrailing)
                        .contentShape(.rect)
                }
                .accessibilityLabel(locale.text("More"))
                .accessibilityIdentifier("more-\(play.sample?.rawValue ?? play.name)")
            }
        }
    }

    private func details(_ play: Play) -> String {
        let steps = locale.text("\(play.steps.count) steps")
        let seconds = Rehearsal(play).duration
        return seconds > 0 ? steps + " · " + locale.text("\(String(format: "%.1f", seconds)) s") : steps
    }

    private func create(_ formation: Formation) {
        let names = Set(store.plays.map(\.name))
        let number = (1...).first { !names.contains(locale.text("Play \($0)")) } ?? 1
        let play = formation.play(named: locale.text("Play \(number)"))
        store.add(play)
        path.append(play.id)
    }

    private func rename() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var play = renaming, !name.isEmpty, name != play.title(in: locale) else { return }
        play.name = name
        play.sample = nil
        store.update(play)
    }

    private var renameIsShown: Binding<Bool> {
        Binding { renaming != nil } set: { if !$0 { renaming = nil } }
    }

    private var deleteIsShown: Binding<Bool> {
        Binding { deleting != nil } set: { if !$0 { deleting = nil } }
    }
}
