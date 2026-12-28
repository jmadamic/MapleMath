# Maple Math — notes for Claude

SwiftUI (iOS 17+) maths game for iPhone and iPad. Local-first: no backend or accounts. The only network use is a child-directed AdMob banner on Home and Results. Repo: jmadamic/MapleMath (**public**, so GitHub Pages can serve docs/site for the App Store privacy/support URLs; never commit secrets).

## Conventions
- **Update README.md and this file in the same change as the code.**
- The project is generated: edit `project.yml`, then run `xcodegen generate`. The `.xcodeproj` is git-ignored. Regenerating resets Xcode signing; re-select team 9J27AKG53J in Xcode before CLI device builds.
- **Never break saved data.** New `GameConfig` fields must be decoded with `decodeIfPresent` and a default (see `init(from:)`). `LeaderboardEntry` stores the whole config, so the same rule applies. Don't change `leaderboardKey`'s format without migrating, or every board splits.
- App icon, home-screen `Logo` and `docs/site/icon.png` all come from `scripts/assets/icon-source.png`; regenerate all three together if the artwork changes.
- Colours come only from `Theme` (light/dark/increased-contrast pairs). Keep text pairs ≥4.5:1; DESIGN.md has the measured ratios.
- New `List`/`Form` screens use `.readableListWidth()` so they stay in a centred column on iPad.
- Accessibility is a requirement: every new control needs a VoiceOver label, ≥44 pt target, Reduce Motion handling and reflow at `dynamicTypeSize.isAccessibilitySize`. See docs/accessibility-audit.md.
- Info.plist is generated from `INFOPLIST_KEY_*` settings plus `MapleMath/Info.plist` (xcodegen `info:` in project.yml) for keys the generator can't express. Edit project.yml, not the plist. Version numbers live in `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`.
- Ads: `MapleMath/Ads/Ads.swift`. Keep them out of gameplay (no ads in GameView or mid-run), keep the child-directed / under-age-of-consent / rated-G settings, and never add an ATT prompt or personalised ads. If ad placement or SDK data use changes, update listing.md (description, privacy answers, review notes) and docs/site/privacy.html together. `-hideAds YES` hides the banner.
- If you add a new required-reason API (file timestamps, disk space, system boot time…) or any data collection, update `MapleMath/Resources/PrivacyInfo.xcprivacy`.
- Write commit messages to a file and use `git commit -F` (heredocs break the permission stream here).

## How it works
- `GameSession` (@Observable, @MainActor) owns a game in one of four modes. Practice and timed: a wrong answer keeps the question and increments `missCount`; timed total = clock + misses × penalty (default 2 s). Quiz and mad minute (`mode.isOneTry`): each question gets one answer; quiz reveals the answer and waits for Next, mad minute moves straight on (`lastMissed`) and ends via `timeUp()` after 60 s. Wrong one-try questions collect in `missed` for the results screen. With auto-check, a typed answer is checked once its digit count reaches the answer's.
- Leaderboard boards are keyed per mode: `leaderboardKey` (timed, format frozen), `quizKey`, `madMinuteKey`. `LeaderboardEntry.kind`/`score` are optional so old files still load; scored boards rank by score, then fewest wrong, then date.
- `GameView` watches `session.phase` with `withObservationTracking` to sync the voice listener and record a finished run (`LeaderboardStore.record` returns its rank).
- Achievements: `AchievementTrack` × `Tier` (72). `GameSession.facts()` → `AchievementStore.record` updates `PlayerStats` and returns new awards; `GameView.finish` records finished games, and practice is recorded when `GameView` closes (Home shows those via `unseen`). Track and tier raw values are saved: add tracks freely, never rename. New `PlayerStats` fields need `decodeIfPresent`. `creditPastRuns` runs once per install (`pastRunsCredited`) and treats a 0.5 s penalty as the default it was then. Results show only the best new tier per track.
- `SpeechAnswerListener` starts a fresh recognition task for each question. A correct number commits at once; a wrong one only after `settleDelay`; operands from the question are ignored.
- Testing tip: `xcrun simctl launch <udid> com.maplemath.app -voiceEnabled NO` overrides defaults via launch arguments. Launch-argument values arrive as strings, so settings read with `object(forKey:) as? Bool` (autoCheck) ignore them; use `xcrun simctl spawn <udid> defaults write com.maplemath.app autoCheck -bool NO` instead. In DEBUG builds, pressing "v" on a hardware keyboard sends the typed number down the voice-answer path (shows the ✓/✗ badge without a mic), and "=" answers the current question correctly. Typing into the simulator with the iOS-simulator `text` action drives the hardware-keyboard path.
- After simulator testing, terminate the app and shut the simulator down.

## Release
- `scripts/archive.sh` runs the tests, archives Release and exports to `build/export`. `--upload` sends it to App Store Connect. **Never run `--upload` without the user's go-ahead.** It stops if the archive contains a Google test AdMob ID (`ca-app-pub-3940256099942544`). Release uses the real IDs in project.yml; Debug overrides the banner with Google's sample unit, so keep that override. The build number defaults to a timestamp, or `BUILD_NUMBER=N`.
- Store listing copy and answers: `docs/app-store/listing.md`. Keep it in step with features, as with the site pages.
- Screenshots: `docs/app-store/screenshots/{iphone-6.3,iphone-6.9,ipad-13}` (6.3" is the required iPhone slot, a `sips` resize of the 6.9" set). Retake them after visible UI changes, using `scripts/screenshots/seed_demo.py <udid>` for demo data. The listing file has the full recipe.
