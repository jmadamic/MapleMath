---
name: Maple Math
description: A family arithmetic trainer with practice and timed modes and dated local leaderboards.
colors:
  paper: "#FBF6EC"
  paper-dark: "#1B1714"
  card: "#FFFFFF"
  card-dark: "#27211C"
  card-border: "#E8DCC6"
  card-border-dark: "#3D342C"
  ink: "#2B1D14"
  ink-dark: "#F6EEE2"
  ink-soft: "#6B5646"
  ink-soft-dark: "#C2B2A1"
  maple: "#B3261E"
  maple-dark: "#FF7A66"
  syrup: "#8A4B08"
  syrup-dark: "#F2B04C"
  correct: "#1E7A46"
  correct-dark: "#5FD38D"
  wrong: "#B3261E"
  wrong-dark: "#FF7A66"
typography:
  question:
    fontFamily: "SF Pro Rounded"
    fontSize: "120px"
    fontWeight: 800
  answer:
    fontFamily: "SF Pro Rounded"
    fontSize: "72px"
    fontWeight: 800
  clock:
    fontFamily: "SF Pro Rounded (monospaced digits)"
    fontSize: "28px"
    fontWeight: 800
  title:
    fontFamily: "SF Pro Rounded"
    fontSize: "34px"
    fontWeight: 800
  body:
    fontFamily: "SF Pro Rounded"
    fontSize: "17px"
    fontWeight: 400
rounded:
  key: "16px"
  tile: "16px"
  button: "18px"
  card: "20px"
  mode-card: "24px"
  pill: "999px"
spacing:
  sm: "8px"
  md: "12px"
  lg: "20px"
  touch: "44px"
  key-phone: "64px"
  key-pad: "84px"
components:
  keypad-key:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.key}"
    size: "{spacing.key-phone}"
  mode-card-practice:
    backgroundColor: "{colors.maple}"
    textColor: "{colors.card}"
    rounded: "{rounded.mode-card}"
  mode-card-timed:
    backgroundColor: "{colors.syrup}"
    textColor: "{colors.card}"
    rounded: "{rounded.mode-card}"
  preset-tile-selected:
    backgroundColor: "{colors.card}"
    borderColor: "{colors.maple}"
    rounded: "{rounded.tile}"
---

# Design System: Maple Math

## Overview

**Creative North Star: "The Sugar Shack"**

Warm birch-paper background, dark bark ink, maple-red and syrup-amber accents. The game screen is a single huge sum, a white answer box, and a chunky keypad. Everything else (setup, leaderboards) is calm iOS structure in the same palette, so the game screen feels loud by contrast.

**Key characteristics**
- SF Pro Rounded everywhere, heavy weights for numbers, monospaced digits wherever numbers change (clock, answers, ranks).
- Two mode colours that mean something: **maple red = Practice** (no clock), **syrup amber = Timed** (the clock, the progress bar, the results time).
- White cards on paper with a hairline warm border; no drop shadows except the keypad's 3 pt "key travel" ledge.
- Light and dark appearances are designed separately (see colours), not inverted.

## Colors

All colours are defined in `Theme.swift` as light/dark pairs.

| Role | Light | Dark | Use |
|---|---|---|---|
| Paper | #FBF6EC | #1B1714 | Screen background |
| Card | #FFFFFF | #27211C | Cards, keys, answer box |
| Card border | #E8DCC6 | #3D342C | Hairline borders |
| Ink | #2B1D14 | #F6EEE2 | Primary text, question |
| Ink soft | #6B5646 | #C2B2A1 | Secondary text |
| Maple | #B3261E | #FF7A66 | App tint, Practice, selection, wrong-answer feedback |
| Syrup | #8A4B08 | #F2B04C | Timed mode, clock, results time |
| Correct | #1E7A46 | #5FD38D | Streaks, "no misses" |
| Bronze / Silver / Gold / Platinum | #D08B52 / #C3C8D0 / #F0BE32 / #8FD6DE | same | Achievement medals only, with ink (#2B1D14) glyphs |

In dark mode, text *on* maple or syrup fills switches to dark paper (#1B1714) rather than white.

### Contrast (measured, WCAG 2.1)
Ink/paper 15.1 (light) and 15.5 (dark); ink-soft/paper 6.4 and 8.6; maple/paper 6.1 and 7.0; white/maple 6.5; white/syrup 6.8; dark-on-syrup 9.4; correct/paper 5.0 and 9.5; maple glyph on its 12% wash 5.4 (light) and 5.1 (dark). Medal glyphs: bronze 5.8, silver 9.7, gold 9.4, platinum 10.0. Every text pair passes AA. The grey "?" placeholder in an empty answer box is decorative, so VoiceOver reads "empty" instead.

### Named Rules
**Mode colour is meaning.** Maple appears on Practice surfaces and selection; syrup only where time is involved. Don't use syrup for anything that isn't the clock or a timed result.

## Typography
SF Pro Rounded via `.system(_, design: .rounded)` with text styles, so Dynamic Type scales everything except the giant question and answer. Those use fixed sizes with `minimumScaleFactor` so long sums such as "100 + 100" still fit on one line.

## Layout
- Content max width 720 pt on the home screen and 640 on results, centred on iPad. Lists (Achievements, Leaderboards, Customise) use the same 720 pt column via `readableListWidth()`.
- Game screen: question area on top with the keypad below (max 520 pt wide). When the window is wider than it is tall and over 700 pt (iPad landscape), the question sits left and the keypad right.
- Mode cards always sit side by side so both are visible without scrolling on iPhone.

## Components
- **Keypad**: 3×4 grid of 1–9, then (± or blank), 0, ⌫. Keys are white with a hairline border and a 3 pt ledge; pressing drops the key 2 pt (skipped with Reduce Motion). The ± key only appears when negative answers are possible.
- **Answer box**: white, 24 pt radius; the border turns maple (3 pt) after a wrong answer and syrup when the answer is revealed in practice. A wrong answer shakes the box (or skips the shake with Reduce Motion).
- **Feedback line**: fixed-height line under the answer ("Not 44. Try again (+0.5s)", "5 in a row!"), with space reserved so the layout never jumps.
- **Clock**: syrup, monospaced, updates every 0.05 s, with a "+0.5s" flash on each miss.
- **Preset tiles**: symbol chip (12% maple wash; solid maple when selected) and label; selected tile gets a 2.5 pt maple border.
- **Mode cards**: solid maple (Practice) and syrup (Timed) cards. Timed shows the best time and who set it.
- **Player chip**: "Playing as Sam ▾" capsule menu on the home screen; "Add a player…" opens an alert.
- **Score rows**: rank disc (maple for #1), name, date and time, total time, misses; the current run is highlighted with a syrup wash.

- **Medal**: 44 pt disc in the tier colour with the track's symbol; an empty outline when nothing is earned. Always beside the written tier name, so colour never carries the meaning alone. Sits above the text at accessibility sizes.

## Accessibility
- Questions read as "9 times 7 equals"; the answer box reads "Your answer, 63" / "empty".
- Wrong answers post a VoiceOver announcement and an error haptic; correct answers give a success haptic.
- Reduce Motion removes the shake, slide transitions, the countdown's numeric roll and press scaling.
- Hardware keyboard: digits, Delete, Return (submit or next), "-" (sign), Escape (clear).
- All targets are at least 44 pt.

## Do's and Don'ts
**Do** keep the game screen to question, answer, keypad and status. **Do** keep text pairs at AA or better in both appearances.
**Don't** add timers, ads or confirmation dialogs between questions. **Don't** use syrup outside timed contexts.
