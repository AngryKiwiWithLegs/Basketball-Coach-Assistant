import Foundation
import Observation

/// All plays on this device. Every change is written to disk straight away.
@Observable
final class PlayStore {
    private struct File: Codable {
        var version = 1
        var plays: [Play]
    }

    private(set) var plays: [Play] = []
    /// Set when the last write failed, so the app can say so instead of losing a play silently.
    var saveFailed = false

    @ObservationIgnored private let url: URL

    init(url: URL = PlayStore.defaultURL) {
        self.url = url
        load()
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "plays.json")
    }

    var recentFirst: [Play] {
        plays.sorted { $0.updatedAt > $1.updatedAt }
    }

    func play(_ id: UUID) -> Play? {
        plays.first { $0.id == id }
    }

    func add(_ play: Play) {
        plays.append(play)
        save()
    }

    /// Stores a changed play. One that was deleted meanwhile stays deleted.
    func update(_ play: Play) {
        guard let index = plays.firstIndex(where: { $0.id == play.id }), plays[index] != play else { return }
        plays[index] = play
        plays[index].updatedAt = .now
        save()
    }

    func duplicate(_ id: UUID, named name: String) {
        guard var copy = play(id) else { return }
        copy.id = UUID()
        copy.name = name
        copy.sample = nil
        copy.updatedAt = .now
        add(copy)
    }

    func delete(_ id: UUID) {
        plays.removeAll { $0.id == id }
        save()
    }

    func deleteAll() {
        plays = []
        save()
    }

    /// Puts back the plays that come with the app and are no longer in the list.
    func addMissingSamples() {
        let present = Set(plays.compactMap(\.sample))
        let now = Date.now
        for (place, sample) in Sample.allCases.enumerated() where !present.contains(sample) {
            var play = sample.play
            play.updatedAt = now.addingTimeInterval(-Double(place))
            plays.append(play)
        }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: url) else {
            // First launch. A file that exists but can't be read right now is left alone.
            if !FileManager.default.fileExists(atPath: url.path) { addMissingSamples() }
            return
        }
        do {
            plays = try JSONDecoder().decode(File.self, from: data).plays
        } catch {
            // Keep an unreadable file aside rather than overwrite it with an empty one.
            let backup = url.deletingPathExtension().appendingPathExtension("unreadable-\(UUID().uuidString).json")
            try? FileManager.default.moveItem(at: url, to: backup)
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(File(plays: plays)).write(to: url, options: .atomic)
            saveFailed = false
        } catch {
            saveFailed = true
        }
    }
}
