# Contributing

Bug reports, ideas and pull requests are welcome.

## Set up

Open `Basketball Coach Assistant.xcodeproj` in Xcode 16.2 or later. The app needs iOS 18.2 and has no dependencies. To run it on your own device, choose your team under Signing & Capabilities, and leave that change out of your pull request.

## Where things are

| Path | What it does |
| --- | --- |
| `Basketball Coach Assistant/Engine/` | Court, plays, examples, undo and the timing of a rehearsal. Foundation only, no interface. |
| `Basketball Coach Assistant/PlayStore.swift` | All plays, written to `Application Support/plays.json` after each change. |
| `Basketball Coach Assistant/Settings.swift` | Language, appearance, units and the other choices. |
| `Basketball Coach Assistant/Views/` | The screens. `CourtDrawing` draws the court to scale; `EditorModel` turns touches into changes. |
| `Basketball Coach Assistant/Localizable.xcstrings` | Chinese texts. The English text is the key. |

Places are stored in metres and turned into points only for drawing. A play stores what was drawn; times, the ball's path and who dribbles are worked out from it. Don't store them.

If `plays.json` can't be understood, the app sets it aside under a new name and starts empty. It is never overwritten.

## Texts

Every text needs English and Simplified Chinese. Pass texts through `locale.text("…")`, so they follow the language chosen in the app. Titles, alerts and menus are drawn by the system and would otherwise follow the device.

## Tests

Run them with <kbd>⌘U</kbd>. Unit tests cover timing, passing, editing and saving; UI tests draw, rehearse and reopen a play, change a speed, turn the device and switch the language and appearance. GitHub Actions runs all of them on an iPhone and an iPad simulator for each pull request.

When you change how a rehearsal is worked out, change its test, [docs/rehearsal.md](docs/rehearsal.md) with its Chinese version, and `LegendView` in `SettingsView.swift`.
