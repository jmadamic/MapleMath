# Maple Math: App Store listing

Copy each field into App Store Connect. Character limits are Apple's, and every field below fits.

## App Information

| Field | Value |
|---|---|
| Name (30) | Maple Math |
| Subtitle (30) | Practise sums. Beat the clock. *(30)* |
| Primary category | Education |
| Secondary category | Games › Educational *(optional)* |
| Content rights | Does not contain, show, or access third-party content |
| Age rating | Answer None / No to every content question → **4+**. If asked about advertising, answer **Yes** (banner ads). Made for Kids: **No** |
| Privacy Policy URL | https://jmadamic.github.io/MapleMath/site/privacy.html |

Other subtitle options: "Times tables, sums & speed" (26), "Maths practice for families" (27).

## App Privacy

The app itself stores everything on the device, but the Google Mobile Ads SDK (AdMob) collects some data to serve and measure ads. Answer **Yes, we collect data from this app**, then tick these, following [Google's App Store data disclosure guidance](https://developers.google.com/admob/ios/privacy/data-disclosure):

| Data type | Collected by AdMob for | Linked to the user? | Used for tracking? |
|---|---|---|---|
| Location › Coarse Location (from the IP address) | Third-Party Advertising, Analytics | No | No |
| Identifiers › Device ID | Third-Party Advertising, Analytics | No | No |
| Usage Data › Product Interaction | Third-Party Advertising, Analytics | No | No |
| Usage Data › Advertising Data | Third-Party Advertising, Analytics | No | No |
| Diagnostics › Crash Data, Performance Data, Other Diagnostic Data | Third-Party Advertising, Analytics | No | No |

"Used for tracking" is **No**: the app never shows the App Tracking Transparency prompt, so the advertising identifier (IDFA) is never available, and every ad request is tagged as child-directed and non-personalised. The label then reads "Data Not Linked to You". Re-check Google's page before submitting in case its list has changed.

## Version 1.0

**Promotional text (170).** You can change this at any time without a new build.

> Race the clock, take a quiz, or see how many you can get right in a mad minute. Dated leaderboards for every player and every setup.

**Description (4000)**

> Maple Math is a math practice game for the whole family. Practise adding, taking away and times tables until they're quick and automatic, then try to beat your best.
>
> FOUR WAYS TO PLAY
> • Practice: endless questions, no clock. Keep a streak going, or tap "Show me the answer" when you're stuck.
> • Quiz: a set of questions, one try each, no clock. See your score out of 20 and a list of the ones to practise.
> • Timed: answer a set of questions as fast as you can. A wrong answer keeps you on the question and adds 2 seconds, so guessing never pays.
> • Mad minute: how many can you get right in 60 seconds?
>
> PRACTISE EXACTLY WHAT YOU NEED
> • One tap for adding, taking away, times tables or a mix
> • Drill a single table, like the 9× table, or any set of tables
> • Choose the number ranges, allow negative answers, and set how many questions and how big the time penalty is
>
> BEAT YOUR BEST
> • Every setup has its own leaderboard, so a 9× table run is only compared with other 9× table runs
> • Every run is dated, so you can see yourself getting faster
> • Several players can share one iPhone or iPad, each with their own name on the board
>
> ANSWER YOUR WAY
> • Big on-screen keypad
> • Hardware keyboard on iPad
> • Optional voice answers: just say the number
>
> MADE FOR EVERYONE
> • Works on iPhone and iPad, in any orientation on iPad
> • VoiceOver, Dynamic Type, Reduce Motion and Increase Contrast support
> • Light and dark mode
>
> NO ACCOUNTS. NO TRACKING.
> Maple Math is free with a small banner ad on the home and results screens, never during a game. Ads are set for a general audience and aren't personalised. Your players and scores stay on your device.

**Keywords (100).** Commas only, no spaces. Leave out words already in the name ("maple", "math").

```
times tables,multiplication,addition,subtraction,arithmetic,mental,quiz,mad minute,drill,kids,facts
```
*(99 characters)*

| Field | Value |
|---|---|
| Support URL | https://jmadamic.github.io/MapleMath/site/support.html |
| Marketing URL | https://jmadamic.github.io/MapleMath/site/ *(optional)* |
| Copyright | 2026 Jordan Adamich |
| Version | 1.0 |

## Next version (after 1.0): achievements

Not in the 1.0 build that was submitted. When the version with achievements is prepared:

**What's New**

> Achievements! 72 to earn in bronze, silver, gold and platinum: perfect quizzes, times to beat, voice answers, your own custom games, and mastering every times table. Everyone who plays gets their own, and scores already on your leaderboards count.

**Description:** add under BEAT YOUR BEST:

> • 72 achievements in bronze, silver, gold and platinum, with progress towards the next one

Also add achievements to the feature list in `docs/site/index.html`, retake the home screenshot (it now has a medal button) and consider one of the achievements screen.

## App Review Information

| Field | Value |
|---|---|
| Sign-in required | No (untick) |
| Contact | your name, phone and email (only App Review sees these) |

**Notes**

> Maple Math is a maths practice game. There are no accounts; players and scores are saved on the device only. The only network use is a Google AdMob banner on the home and results screens (never during a game). Every ad request is tagged child-directed and under the age of consent, limited to General-audience content, and the app never asks for tracking permission, so ads are not personalised.
>
> Voice answers are optional and off by default. Turn them on in Customise › Answer by voice. The app then asks for microphone and speech recognition access, and listens only while a question is on screen. If the device supports on-device recognition, it is used.
>
> To try every mode quickly: on the home screen pick "Adding", then tap Practice, Quiz, Timed or Mad minute. Leaderboards are under the trophy at the top right.

## Screenshots

In `docs/app-store/screenshots/`:

| Folder | Device | Size | App Store Connect slot |
|---|---|---|---|
| `iphone-6.3/` | iPhone 16 Pro Max, scaled | 1206 × 2622 | iPhone with Dynamic Island (medium display), **required** |
| `iphone-6.9/` | iPhone 16 Pro Max | 1320 × 2868 | iPhone with Dynamic Island (large display), optional |
| `ipad-13/` | iPad Pro 13-inch (M4) | 2064 × 2752 | iPad 13" Display |

Upload them in filename order; the first three are what people see in search results. App Store Connect now requires the 6.1"/6.3" iPhone size, not 6.9". The `iphone-6.3/` set is the 6.9" set resized with `sips -z 2622 1206` (the aspect ratios match), so regenerate it whenever the 6.9" shots change. Drop the files in the version's Media Manager ("View All Sizes in Media Manager"); in a narrow browser window the version page hides the "App Previews and Screenshots" tab.

1. `01-home`: the four modes, with family bests
2. `02-timed`: a timed run on the 9× table
3. `03-mad-minute`: mad minute, 13–14 right with the clock running
4. `04-quiz-results`: quiz score 18/20 with the "To practise" list
5. `05-leaderboards`: boards grouped into Timed, Quiz and Mad minute
6. `06-customise`: operations, tables, penalty and players

To retake them: build the app for the simulator, install it, then run `python3 scripts/screenshots/seed_demo.py <udid>`. That writes demo players (Sam, Ava, Mum, Dad) and 15 runs dated relative to now. Set the status bar with `xcrun simctl status_bar <udid> override --time 9:41 …`, and capture with `xcrun simctl io <udid> screenshot <file>`. In DEBUG builds, typing "=" on a hardware keyboard answers the current question correctly. Launch with `xcrun simctl launch <udid> com.maplemath.app -hideAds YES` to leave the ad banner out, as in the current set.
