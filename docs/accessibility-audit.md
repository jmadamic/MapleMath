## Accessibility Audit: Maple Math 1.0
**Standard:** WCAG 2.1 AA (applied to native iOS) | **Date:** 2026-12-04 | **Method:** code review + iPhone 16 / iPad Pro 11" simulators (light, landscape, Accessibility XL text)

### Summary
**Issues found:** 4 | **Critical:** 0 | **Major:** 3 | **Minor:** 1. All four were fixed in this build.

### Findings (all fixed)
| # | Issue | WCAG | Severity | Fix |
|---|---|---|---|---|
| 1 | VoiceOver wasn't told when a new question appeared after a correct answer or the countdown | 4.1.3 Status messages | 🟡 Major | Announce "Correct. Next: 9 times 4" and "Go! …" |
| 2 | Preset tiles broke words mid-word ("Tim-es ta-bles") at accessibility text sizes | 1.4.4 Resize text / 1.4.10 Reflow | 🟡 Major | Single column at accessibility sizes |
| 3 | Mode cards and setup summary were squeezed side by side at accessibility sizes | 1.4.10 Reflow | 🟡 Major | Stack vertically at accessibility sizes |
| 4 | Card and key borders are 1.2:1 against the paper background | 1.4.11 Non-text contrast | 🟢 Minor | Increase Contrast now uses borders of 3.9–4.4:1 and darker secondary text. The default is acceptable because keys carry text labels. |

### Already compliant
- **Contrast 1.4.3:** every text pair passes AA in light and dark (lowest is 4.96:1, correct-green on paper). Full table in DESIGN.md.
- **Use of colour 1.4.1:** wrong answers show text ("Not 44. Try again") as well as a red border; selection uses a border, fill and the VoiceOver "selected" trait.
- **Targets 2.5.5:** all controls are at least 44 pt; keypad keys are 64 pt (iPhone) and 84 pt+ (iPad), scaling with Dynamic Type.
- **Keyboard 2.1.1:** standard controls work with Full Keyboard Access; the game takes digits, Delete, Return, "-" and Escape from a hardware keyboard.
- **Name/role/value 4.1.2:** keypad keys, close, ±, delete, answer box ("Your answer, 63 / empty"), clock ("Time, 12.4 seconds"), progress ("7 of 20 answered"), table chips ("9 times table, selected") and score rows (one combined label) all have names.
- **Motion 2.3.3:** with Reduce Motion, the shake, slide, countdown roll and press-scale effects are removed.
- **Timing 2.2.1:** the timed mode is the essential point of the game (exception), and Practice offers the same content with no clock.
- **Error identification 3.3.1:** misses are described in text and announced.

### Not verified
- Live VoiceOver and Voice Control sessions on a physical device.
- Speech-recognition answering on a device (the simulator only showed the permission prompt).
