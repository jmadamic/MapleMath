# Maple Math

A maths practice game for the whole family, on iPhone and iPad. Practise adding, taking away and times tables, then race the clock on dated, per-setup leaderboards. Players and scores stay on the device: no accounts, no backend. Free, with a child-directed AdMob banner on the home and results screens (never during a game).

## Features

- **Practice mode.** Endless random questions with no clock. Shows how many you've done and your streak; "Show me the answer" reveals it and moves on.
- **Quiz.** A fixed number of questions (10, 20, 30 or 50), no clock, one try each. A wrong answer shows the right one and you tap Next. You get a score like 17/20 and a list of the questions to practise.
- **Timed challenge.** A fixed number of questions against the clock. A wrong answer keeps you on the same question and adds a penalty (0, 0.5, 1, 2, 3 or 5 s; default 2 s, big enough that fast guessing never beats working it out). Starts with a 3‑2‑1 countdown.
- **Mad minute.** 60 seconds, one try each: a wrong answer moves straight on (showing the right answer), so guessing just burns time. Score is how many you got right, ties broken by fewest wrong.
- **Customisation**
  - One-tap presets: Adding, Taking away, Times tables, Mix it up, and any single table ("9× table").
  - Turn each operation on or off, and set number ranges for adding and taking away (0–100).
  - Allow negative answers in taking away (adds a ± key).
  - Pick any set of times tables (1–12) and what they're multiplied by (0–20). Questions come both ways round (9 × 7 and 7 × 9).
  - Check answers automatically as soon as enough digits are typed, or use a Go button.
- **Leaderboards.** Grouped into Timed, Quiz and Mad minute sections. Every distinct setup gets its own board per mode (e.g. "Timed: 9× table · 20 questions · +2s per miss", "Quiz: 9× table · 20 questions", "Mad minute: 9× table"). Each run is saved with the date and time, player, and its time or score plus misses. You can filter by player, swipe to delete a run, clear a board, or tap "Play this setup".
- **Achievements.** 72 of them: 18 tracks, each with bronze, silver, gold and platinum (perfect quizzes, times to beat, voice answers, customised games, streaks, mastering all 12 tables and more). Each player has their own, under the medal on the home screen, with progress towards the next tier. New ones show on the results screen, or on Home after practice. Runs already on the leaderboards are credited the first time the update opens (the old 0.5 s default penalty doesn't count as a customised game).
- **Players.** Several people can share one device: "Playing as …" on the home screen switches player or adds one. Players are managed in Customise.
- **Voice answers (optional).** Say the answer ("sixty three"). A correct number counts straight away; a wrong one only after a short pause (0.7, 1 or 1.5 s), so partial results like "sixty…" aren't penalised. Uses on-device recognition when available. Numbers that appear in the question are ignored, so reading the question aloud doesn't count as a miss. Each spoken answer flashes for 1.5 s as a badge, green ✓ if right or red ✗ if wrong, so you can see what was heard.
- **iPad.** Works in every orientation; in landscape the question and keypad sit side by side. Home, results and the list screens keep to a centred column on wide screens. Hardware keyboard: digits, Delete, Return, `-`, Esc.
- **Accessibility.** VoiceOver labels and announcements, Dynamic Type (layouts reflow at accessibility sizes), Reduce Motion, Increase Contrast, AA contrast in light and dark. See [docs/accessibility-audit.md](docs/accessibility-audit.md).

## Storage

| What | Where |
|---|---|
| Current setup, players, preferences | `UserDefaults` (`config.v1`, `players`, `playerName`, `autoCheck`, `voiceEnabled`, `voiceSettleDelay`) |
| Leaderboards | `Application Support/leaderboards.json` (ISO-8601 dates; up to 100 runs per board) |
| Achievements | `Application Support/achievements.json` (per player: running totals, and the date each tier was earned) |

`GameConfig` decodes field by field with defaults, so older saves keep loading as fields are added. `LeaderboardEntry.kind` (`timed`/`quiz`/`madMinute`) and `score` are optional; runs saved before they existed decode as timed.

Achievements are permanent: deleting a run, a board or a player doesn't remove them. Awards are saved as `track.tier` strings (e.g. `perfectQuiz.gold`), so the raw values in `Achievement.swift` must not be renamed. Changing a target only affects tiers not yet earned.

The default timed penalty went from 0.5 s to 2 s in Dec 2026. On first launch after the update, a saved setup still on 0.5 s moves to 2 s once (flag `penaltyDefault.v2`); choosing 0.5 s again afterwards sticks. Old +0.5s runs stay on their own boards.

## Project layout

```
MapleMath/
  App/MapleMathApp.swift          entry point; injects AppSettings, LeaderboardStore, AchievementStore
  Models/GameConfig.swift         operations, ranges, tables, presets, leaderboard key
  Models/Question.swift           Question + QuestionGenerator (no immediate repeats)
  Models/Achievement.swift        achievement tracks, tiers, targets and rules; per-player totals
  Game/GameSession.swift          practice/timed/quiz/mad-minute engine: typing, auto-check, misses, clocks
  Speech/SpokenNumberParser.swift "sixty three" / "for" / "negative four" → numbers
  Speech/SpeechAnswerListener.swift  mic + SFSpeechRecognizer, settle-delay logic
  Stores/AppSettings.swift        preferences + players (UserDefaults)
  Stores/LeaderboardStore.swift   JSON-file leaderboards
  Stores/AchievementStore.swift   JSON-file achievements; credits past leaderboard runs once
  Views/                          Home, Setup, Game, Keypad, Results, Leaderboards, Achievements, Theme
  Ads/Ads.swift                   AdMob start-up (child-directed, rated G) + AdBanner view
  Resources/PrivacyInfo.xcprivacy privacy manifest: no tracking, no data collected by the app, UserDefaults (CA92.1)
  Info.plist                      keys the generated plist can't hold (launch screen, encryption flag)
MapleMathTests/                   generator, config keys, parser, session, stores, achievements, players
docs/site/                        static site: home, privacy policy, support (host for the App Store URLs)
scripts/assets/icon-source.png    original 1254px artwork for the app icon, home-screen logo and site icon
PRODUCT.md / DESIGN.md            Impeccable product + design context
```

## Build & run

```bash
brew install xcodegen
xcodegen generate
open MapleMath.xcodeproj
```

Command-line tests:

```bash
xcodebuild -scheme MapleMath -destination 'platform=iOS Simulator,name=iPhone 16' test
```

Signing uses Jordan's paid Apple Developer Program team `9J27AKG53J` (bundle id `com.maplemath.app`, registered to that team). Development installs last a year rather than 7 days. If a CLI device build ever reports "No Account for Team" after `xcodegen generate`, re-select the team once in Xcode's Signing & Capabilities.

## Release readiness

Already in the app:

- Privacy manifest (`PrivacyInfo.xcprivacy`) declaring no tracking, no data collected by the app itself, and the UserDefaults required-reason API (CA92.1). The AdMob SDK brings its own manifest.
- `ITSAppUsesNonExemptEncryption = NO` (the app uses no encryption), so uploads skip the export-compliance question.
- Launch screen in the paper colour (`LaunchBackground`, light and dark) instead of a white flash.
- Copyright string, education category, microphone and speech usage strings.
- App icon: maple leaf with + − × ÷, 1024×1024 RGB, no alpha (resized from `scripts/assets/icon-source.png`). The same artwork is the `Logo` image on the home screen and `docs/site/icon.png`.
- Version numbers come from `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `project.yml`; bump them there.

Privacy policy and support pages live in `docs/site/` (plain HTML + CSS, light/dark) and are served by GitHub Pages from `main` › `/docs`. The repo is public for this.

- Privacy Policy URL: https://jmadamic.github.io/MapleMath/site/privacy.html
- Support URL: https://jmadamic.github.io/MapleMath/site/support.html
- Marketing URL (optional): https://jmadamic.github.io/MapleMath/site/

The App Store Connect record "Maple Math" exists. Everything to paste into it is in [`docs/app-store/listing.md`](docs/app-store/listing.md): subtitle, description, keywords, age-rating answers, privacy answers and review notes. Screenshots are in `docs/app-store/screenshots/` (iPhone 6.3", which App Store Connect requires, plus 6.9" and iPad 13"). To retake them, seed the simulator with `scripts/screenshots/seed_demo.py`.

Building for the store:

```bash
scripts/archive.sh            # tests, Release archive, export an .ipa to build/export (stays on this Mac)
scripts/archive.sh --upload   # same, but uploads to App Store Connect / TestFlight
```

The build number defaults to the current date and time (`YYYYMMDDHHMM`); override it with `BUILD_NUMBER=7 scripts/archive.sh`. Export settings are in `scripts/ExportOptions.plist` (team 9J27AKG53J, automatic signing). Uploading uses the Apple ID signed in to Xcode.

## Ads

The Google Mobile Ads SDK (AdMob, Swift Package `swift-package-manager-google-mobile-ads`) shows a full-width adaptive banner (capped at 60 pt on iPhone, 90 pt on iPad) at the bottom of Home and Results. There are none in GameView. `Ads.start()` runs in the app's `init` and sets `ageRestrictedTreatment = .child` (child-directed under COPPA, under the age of consent under GDPR) and rated G (`maxAdContentRating = .general`) for every request. There is no App Tracking Transparency prompt. The banner has no height until an ad loads and collapses again if loading fails, so the app works offline.

- IDs are build settings in `project.yml`: `ADMOB_APP_ID` (goes to `GADApplicationIdentifier`) and `ADMOB_BANNER_ID`. They hold the real AdMob app *Maple Math* (iOS) and its *Home banner* unit. Debug builds override `ADMOB_BANNER_ID` with Google's sample unit, so development builds (simulator or your own phone) only show "Test mode" ads. Never tap real ads on your own devices. `scripts/archive.sh` stops if the archived app still contains a Google test ID.
- The child treatment and G rating are sent with every request from code; the AdMob console has no per-app switch for them.
- AdMob shows *Limited ad serving* until the app is live on the App Store and linked under Apps › Maple Math › Add store. AdMob then reviews the app, which usually takes a few days.
- `-hideAds YES` as a launch argument hides the banner (screenshots, UI tests).
- The App Store privacy answers and the privacy policy describe what the SDK collects. See `docs/app-store/listing.md`.

## Design tooling

[Impeccable](https://github.com/pbakaus/impeccable) is installed per project in `.claude/skills/impeccable` and `.claude/agents`. Its hooks live in `.claude/settings.local.json` (git-ignored), and its engine binary (`scripts/bin/`) is re-downloaded on demand. PRODUCT.md and DESIGN.md are the design authority.
