# How a rehearsal works

[简体中文](rehearsal.zh-CN.md)

This describes what the app does with a drawn play. The code is in [`Engine/`](../Basketball%20Coach%20Assistant/Engine).

## Court and players

- The court is half of a FIBA court, 15 m wide and 14 m deep. Every place is stored in metres.
- Up to 5 attackers and 5 defenders.
- Each player has one speed for the whole play, from 2 to 8 m/s in steps of 0.5. New players get 5 m/s.
- The app names the speeds: jog below 3.5 m/s, steady below 5.5, fast below 7, sprint from 7.

## Steps

- A play has 1 to 12 steps. In each one, every player can make one run or screen, and there can be one pass.
- Everything in a step starts together, except a pass drawn after the passer's run.
- The step ends when the last run and the pass are finished. Whoever is done earlier waits.
- Starting places are set in step 1. Later steps begin where the previous one ended.

## Runs and screens

- Time is the length of the line divided by the player's speed.
- A line drawn by hand is evened out first, so a shaky finger doesn't add distance. Lines under half a metre are ignored.
- A run with the ball is a dribble, at the same speed. The ball handler can't screen: that line becomes a dribble.
- Drawing a second run or screen for the same player in a step replaces the first.

## Passes

- The ball flies in a straight line at 9 m/s.
- Run drawn first, then the pass: the ball leaves at the end of the run. Pass drawn first, or no run: it leaves at the start of the step.
- A moving receiver is led: the ball goes to the place where both arrive at the same moment.
- The receiver has the ball from then on.

## The gap

- The gap is the distance between the centres of an attacker and the nearest defender.
- It is shown for the player with the ball. While a pass is in the air, it is shown for the receiver.
- Settings can show it for all attackers or turn it off. Unless it is off, selecting an attacker shows theirs too.

## After a change

- Moving a player or changing an earlier step moves the start of the later runs with it. Their ends stay where they were drawn.
- Passes from a player who no longer has the ball are removed, and the app says how many.

## What it leaves out

- Players keep a constant speed: they don't speed up, slow down or tire.
- Defenders do only what is drawn.
- Nobody is slowed or stopped by a screen or by another player.
- Passes are never intercepted or missed.

The app shows distances and times. Judging the play is up to the coach.
