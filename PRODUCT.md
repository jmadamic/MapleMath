# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Stack
Native SwiftUI (iOS 17+), iPhone and iPad, project generated with xcodegen. No backend: everything is stored on the device.

## Users
The whole family, kids and adults, taking turns on a shared iPhone or iPad. Several people play on one device, so every timed result is labelled with who set it. Sessions are short: a few minutes of practice, or a timed run to beat a best time or a sibling's.

## Product Purpose
Practise simple arithmetic (adding, taking away, times tables) until it's fast and automatic. Practice mode is endless and clock-free; quiz gives a score out of N with no clock; timed mode turns a fixed set of questions into a race against your own dated history; mad minute counts how many you get right in 60 seconds. Success is a player choosing to play again to beat their time, and getting visibly faster at a specific skill (e.g. the 9× table) over days.

## Positioning
Every setup is its own race. Any combination of operations, number ranges, chosen tables, question count and miss penalty gets its own local, dated leaderboard, so "9× table, 20 questions" is a different board from "all tables, 10 questions." In timed mode a wrong answer never lets you skip ahead: you stay on the question until it's right, and each miss adds 2 seconds by default, so guessing fast never beats working it out. Quiz and mad minute give one try per question, so a guess just costs you a point. Answers can be typed, entered from a hardware keyboard, or spoken.

## Operating Context
- Held in hand or flat on a table; iPhone is portrait only, iPad works in every orientation (landscape puts the question beside the keypad).
- Answers are checked automatically as soon as enough digits are typed (optional Go button instead).
- Voice answers use on-device speech recognition when available; a correct number counts immediately, a wrong one only after a short pause.
- Players switch from the home screen ("Playing as …").

## Capabilities and Constraints
- Local-first. Settings live in UserDefaults; leaderboards and achievements are one JSON file each in Application Support. No accounts, sync or analytics.
- Free with ads: one AdMob banner at the bottom of Home and Results, never in a game. Every request is child-directed, under age of consent, rated G; no ATT prompt, so nothing personalised. The app works fully offline (the banner just collapses).
- Signed with Jordan's paid Apple Developer Program team (9J27AKG53J); headed for the App Store.
- Must never silently lose leaderboard history or achievements; saved data must keep decoding as fields are added.

## Accessibility
No specific needs were named; cover the standard set fully: VoiceOver labels for every question, answer and key; Dynamic Type; Reduce Motion (no shake or slide animations); WCAG AA contrast in light and dark; 44 pt minimum targets (keypad keys are 64 pt+ on iPhone, 84 pt+ on iPad); hardware keyboard input.

## Brand Commitments
Name: Maple Math. Canadian maple theme (maple red, syrup amber). No other brand assets are committed.

## Evidence on Hand
None yet: no users beyond the family, no metrics. Do not invent any.

## Product Principles
1. Speed is the game: nothing between seeing a question and answering it, no confirmation taps in timed mode.
2. Wrong is a speed bump, not a dead end: stay on the question, show what you entered, add the penalty, move on once you get it.
3. Every result is dated and attributed so progress is visible over time.
4. Customisation should be one tap for the common cases (Adding, Taking away, Times tables, Mix, one table) and a single screen for everything else.
5. Encouraging tone for kids, never patronising for adults.
