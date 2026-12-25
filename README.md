# Basketball Coach Assistant

Rehearse a play before you call it. Draw it on a half court, give every player a real speed, and watch whether the pass gets there before the defender does. For iPhone and iPad.

战术彩排板：在半场上画好战术，给每名球员设定真实速度，按下播放，就能看出来不来得及。支持 iPhone 和 iPad。

## What it does

- **Real distances, real time.** The court is a FIBA half court in metres. A longer run takes longer, a slower player arrives later, and the pass has to fly there.
- **Step by step.** Everything in a step happens together; the next step starts when everyone has arrived. That is how a screen comes before the cut.
- **The gap.** During a rehearsal the distance from the ball handler to the nearest defender is on the court, and each step lists who arrives when.
- **Change a speed and watch again.** Tap any player while rehearsing, move the slider, and the play is worked out anew. Slow motion and scrubbing included.
- **Coaching notation.** Solid line: run. Zigzag: dribble. Dashed: pass. T-shaped end: screen. A run with the ball becomes a dribble by itself.
- **Saved as you draw,** with undo and redo. Three example plays: pick and roll, give and go, backdoor cut.
- **English and Simplified Chinese**, light and dark, metres or feet.

Nothing leaves the device: no account, no network, no tracking.

## What a rehearsal leaves out

Players move at a constant speed. Defenders do only what you draw, and nobody slows down or steps around when they meet a screen or another player. The app shows distances and times; judging the play is up to the coach.

## Project layout

| Path | What it does |
| --- | --- |
| `Engine/` | Court, plays, and the timing of a rehearsal. Foundation only, no interface. |
| `PlayStore.swift` | All plays, written to `Application Support/plays.json` after each change. |
| `Settings.swift` | Language, appearance, units and the other choices. |
| `Views/` | The screens. `CourtDrawing` draws the court to scale; `EditorModel` turns touches into changes. |
| `Localizable.xcstrings` | Chinese texts. The English text is the key. |

## Building and testing

Open `Basketball Coach Assistant.xcodeproj` in Xcode 16.2 or later (iOS 18.2+). Unit tests cover timing, passing, editing and saving; UI tests draw and rehearse plays. GitHub Actions runs both on an iPhone and an iPad simulator.

## Changelog

- **1.1** Real distances and speeds, steps, ball and passes, distance to the nearest defender, saved plays, undo and redo, example plays, Chinese, light mode, portrait, settings, app icon, and a court drawn by the app itself.
- **1.0** First version.

## License

[MIT](LICENSE)
