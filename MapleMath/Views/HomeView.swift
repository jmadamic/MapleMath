import SwiftUI

struct GameLaunch: Identifiable {
    let id = UUID()
    let mode: GameSession.Mode
}

struct HomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(LeaderboardStore.self) private var leaderboards
    @Environment(AchievementStore.self) private var achievements
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var launch: GameLaunch?
    @State private var showingSetup = false
    @State private var showingAchievements = false
    @State private var addingPlayer = false
    @State private var newPlayerName = ""
    @ScaledMetric(relativeTo: .largeTitle) private var logoSize: CGFloat = 44

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    if !achievements.unseen.isEmpty { newAchievements }
                    presetSection
                    setupSummary
                    modeButtons
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) { AdBanner() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAchievements = true } label: {
                        Label("Achievements", systemImage: "medal")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        LeaderboardsView()
                    } label: {
                        Label("Leaderboards", systemImage: "trophy")
                    }
                }
            }
            .navigationDestination(isPresented: $showingSetup) { SetupView() }
            .navigationDestination(isPresented: $showingAchievements) { AchievementsView() }
            .onChange(of: settings.playerName) { achievements.markSeen() }
            .fullScreenCover(item: $launch) { launch in
                GameView(mode: launch.mode, config: settings.config)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image("Logo")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: logoSize, height: logoSize)
                    .clipShape(RoundedRectangle(cornerRadius: logoSize * 0.225, style: .continuous))
                    .accessibilityHidden(true)
                Text("Maple Math")
            }
            .font(Theme.rounded(.largeTitle, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
            Text("Practise your sums, then race the clock.")
                .font(Theme.rounded(.body))
                .foregroundStyle(Theme.inkSoft)
            playerMenu
                .padding(.top, 6)
        }
    }

    /// "Playing as Sam ▾" — switch players without leaving the home screen.
    private var playerMenu: some View {
        Menu {
            ForEach(settings.players, id: \.self) { name in
                Button {
                    settings.playerName = name
                } label: {
                    if name == settings.playerName {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
            Divider()
            Button("Add a player…", systemImage: "person.badge.plus") {
                newPlayerName = ""
                addingPlayer = true
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.fill")
                    .accessibilityHidden(true)
                Text(settings.players.isEmpty ? "Who's playing?" : "Playing as \(settings.displayName)")
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.bold))
                    .accessibilityHidden(true)
            }
            .font(Theme.rounded(.subheadline, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Theme.card, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.cardBorder))
        }
        .accessibilityLabel(settings.players.isEmpty ? "Choose who's playing" : "Playing as \(settings.displayName). Change player")
        .alert("Add a player", isPresented: $addingPlayer) {
            TextField("Name", text: $newPlayerName)
                .textInputAutocapitalization(.words)
            Button("Add") { settings.addPlayer(newPlayerName) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their times will be labelled with this name.")
        }
    }

    /// Shown after practice, which has no results screen to announce them on.
    private var newAchievements: some View {
        let earned = achievements.unseen.bestPerTrack
        return Button { showingAchievements = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "medal.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.maple)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(earned.count == 1 ? "New achievement" : "\(earned.count) new achievements")
                        .font(Theme.rounded(.headline, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(earned.map(\.name).joined(separator: ", "))
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows all achievements")
    }

    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What are we practising?")
                .font(Theme.rounded(.headline, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 320 : 150), spacing: 12)], spacing: 12) {
                ForEach(Preset.main) { preset in
                    PresetTile(preset: preset, isSelected: preset.matches(settings.config)) {
                        settings.config = preset.applied(to: settings.config)
                    }
                }
                timesTableMenu
            }
        }
    }

    private var selectedTable: Int? {
        let c = settings.config
        return c.operations == [.multiply] && c.tables.count == 1 ? c.tables.first : nil
    }

    private var timesTableMenu: some View {
        Menu {
            ForEach(GameConfig.tableChoices, id: \.self) { n in
                Button("\(n)× table") { settings.config = Preset.table(n).applied(to: settings.config) }
            }
        } label: {
            PresetTileLabel(
                symbol: selectedTable.map { "\($0)×" } ?? "?×",
                name: selectedTable == nil ? "One table…" : "\(selectedTable!)× table",
                isSelected: selectedTable != nil
            )
        }
        .accessibilityLabel(selectedTable.map { "\($0) times table, selected. Choose a different table" } ?? "Practise one times table")
    }

    private var setupSummary: some View {
        Button {
            showingSetup = true
        } label: {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    Text(settings.config.title)
                        .font(Theme.rounded(.title3, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(settings.config.rangeDetail)
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                    if settings.voiceEnabled {
                        Label("Answer by voice is on", systemImage: "mic.fill")
                            .font(Theme.rounded(.subheadline, weight: .medium))
                            .foregroundStyle(Theme.maple)
                    }
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
                Text("Customise")
                    .font(Theme.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.maple)
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .accessibilityHidden(true)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Change numbers, tables, question count and answering options")
    }

    private var modeButtons: some View {
        let config = settings.config
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Stacked at accessibility text sizes so nothing gets squeezed.
                VStack(spacing: 12) {
                    practiceCard
                    quizCard
                    timedCard
                    madMinuteCard
                }
            } else {
                // Untimed on the top row, against the clock below. Cards in a row share a height.
                Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                    GridRow {
                        practiceCard
                        quizCard
                    }
                    GridRow {
                        timedCard
                        madMinuteCard
                    }
                }
            }
        }
        .disabled(!config.isPlayable)
        .overlay(alignment: .bottom) {
            if !config.isPlayable {
                Text("Pick at least one operation (and a times table) to play.")
                    .font(Theme.rounded(.footnote, weight: .medium))
                    .foregroundStyle(Theme.wrong)
                    .offset(y: 28)
            }
        }
    }

    private func best(_ key: String, empty: String) -> String {
        leaderboards.best(for: key).map { "Best \($0.scoreLabel) · \($0.playerName)" } ?? empty
    }

    private var practiceCard: some View {
        ModeCard(
            title: "Practice",
            icon: "infinity",
            blurb: "No clock. Keep going as long as you like.",
            footnote: nil,
            fill: Theme.maple,
            foreground: Theme.onMaple
        ) { launch = GameLaunch(mode: .practice) }
    }

    private var quizCard: some View {
        ModeCard(
            title: "Quiz",
            icon: "checklist",
            blurb: "\(settings.config.questionCount) questions, one try each. No clock.",
            footnote: best(settings.config.quizKey, empty: "No score yet"),
            fill: Theme.quiz,
            foreground: Theme.onQuiz
        ) { launch = GameLaunch(mode: .quiz) }
    }

    private var timedCard: some View {
        ModeCard(
            title: "Timed",
            icon: "stopwatch",
            blurb: settings.config.timedDetail + ".",
            footnote: best(settings.config.leaderboardKey, empty: "No best time yet"),
            fill: Theme.syrup,
            foreground: Theme.onSyrup
        ) { launch = GameLaunch(mode: .timed) }
    }

    private var madMinuteCard: some View {
        ModeCard(
            title: "Mad minute",
            icon: "bolt.fill",
            blurb: "60 seconds. How many can you get right?",
            footnote: best(settings.config.madMinuteKey, empty: "No score yet"),
            fill: Theme.pine,
            foreground: Theme.onPine
        ) { launch = GameLaunch(mode: .madMinute) }
    }
}

private struct PresetTile: View {
    let preset: Preset
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PresetTileLabel(symbol: preset.symbol, name: preset.name, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct PresetTileLabel: View {
    let symbol: String
    let name: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(symbol)
                .font(Theme.rounded(.title2, weight: .heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(minWidth: 44, minHeight: 44)
                .foregroundStyle(isSelected ? Theme.onMaple : Theme.maple)
                .background(isSelected ? Theme.maple : Theme.maple.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(name)
                .font(Theme.rounded(.body, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isSelected ? Theme.maple : Theme.cardBorder, lineWidth: isSelected ? 2.5 : 1)
        )
        .contentShape(Rectangle())
    }
}

private struct ModeCard: View {
    let title: String
    let icon: String
    let blurb: String
    let footnote: String?
    let fill: Color
    let foreground: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 28, weight: .bold))
                    .frame(height: 34, alignment: .leading)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Theme.rounded(.title2, weight: .heavy))
                Text(blurb)
                    .font(Theme.rounded(.subheadline, weight: .medium))
                    .opacity(0.92)
                    .fixedSize(horizontal: false, vertical: true)
                if let footnote {
                    Text(footnote)
                        .font(Theme.rounded(.footnote, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(foreground.opacity(0.16), in: Capsule())
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(foreground)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
