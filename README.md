# Basketball Coach Assistant

[简体中文](README.zh-CN.md)

Rehearse a play before you call it. Draw it on a half court, give every player a real speed, and watch whether the pass gets there before the defender does. For iPhone and iPad.

<p align="center">
  <img src="docs/images/draw-en.jpg" width="220" alt="Pick and roll, first step: the screen and the defender who follows">
  <img src="docs/images/rehearse-en.jpg" width="220" alt="End of the rehearsal: the roller has the ball with the nearest defender 1.1 m away">
  <img src="docs/images/speed-en.jpg" width="220" alt="The same play with that defender slowed down to a jog">
</p>

## What it does

- **Real distances, real time.** The court is a FIBA half court in metres. A longer run takes longer, a slower player arrives later, and the ball needs time to fly.
- **Step by step.** Everything in a step happens together. The next step starts when every run and the pass are finished, so a screen can come before the cut.
- **The gap.** A rehearsal shows the distance from the player with the ball to the nearest defender, and lists when each runner arrives.
- **Change a speed and watch again.** Tap a player, move the slider, and the play is worked out anew. Scrub through it, or play it at half or quarter speed.
- **Coaching notation.** Solid line: run. Zigzag: dribble. Dashed line: pass. T-shaped end: screen. A run with the ball becomes a dribble by itself.
- **Drive and kick, or pass and cut.** Draw the run first and the pass leaves at its end. Draw the pass first and the player cuts after it.

[How a rehearsal is worked out, and what it leaves out](docs/rehearsal.md)

## Around it

- **Start quickly** with 5 on 5, 3 on 3 or an empty court, or open one of three examples: pick and roll, give and go, backdoor cut.
- **Saved as you draw.** Undo and redo while you edit; rename, duplicate or delete a play from the list.
- **Portrait and landscape**, light and dark, English and Simplified Chinese.
- **Settings** hold the language, appearance, metres or feet, whose distance is shown, keeping the screen on, restoring the examples and deleting all plays.

Nothing leaves the device: no account, no network, no tracking.

## Install

The app is not in the App Store. Build it with Xcode 16.2 or later for a device or simulator with iOS 18.2 or later:

1. Clone this repository and open `Basketball Coach Assistant.xcodeproj`.
2. For your own device, choose your team under Signing & Capabilities.
3. Run.

## More

- [Changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md): how the code is laid out, texts and tests
- [Report a problem or suggest a feature](https://github.com/AngryKiwiWithLegs/Basketball-Coach-Assistant/issues/new/choose)

## License

[MIT](LICENSE)
