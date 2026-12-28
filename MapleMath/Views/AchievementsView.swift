import SwiftUI

/// Every achievement track for one player, with the tiers earned and what's next.
struct AchievementsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AchievementStore.self) private var achievements
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// nil = whoever is playing now
    @State private var chosenPlayer: String?

    private var player: String { chosenPlayer ?? settings.displayName }

    /// Current players first, then anyone else who has a record.
    private var names: [String] {
        var list = settings.players
        if !list.contains(settings.displayName) { list.insert(settings.displayName, at: 0) }
        return list + achievements.playerNames.subtracting(list).sorted()
    }

    var body: some View {
        List {
            Section {
                if names.count > 1 {
                    Picker("Player", selection: Binding(get: { player }, set: { chosenPlayer = $0 })) {
                        ForEach(names, id: \.self) { Text($0).tag($0) }
                    }
                    .font(Theme.rounded(.body, weight: .semibold))
                    .frame(minHeight: 44)
                }
                summary
            }
            .listRowBackground(Theme.card)

            ForEach(AchievementTrack.Group.allCases) { group in
                Section {
                    ForEach(group.tracks) { track in
                        NavigationLink {
                            AchievementTrackView(track: track, player: player)
                        } label: {
                            TrackRow(track: track, player: player)
                        }
                    }
                } header: {
                    Text(group.rawValue)
                        .font(Theme.rounded(.headline, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .textCase(nil)
                        .accessibilityAddTraits(.isHeader)
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .readableListWidth()
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("Achievements")
        .onAppear { achievements.markSeen() }
    }

    private var summary: some View {
        let earned = achievements.earnedCount(by: player)
        let total = Achievement.all.count
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return VStack(alignment: .leading, spacing: 14) {
            ProgressView(value: Double(earned), total: Double(total)) {
                Text("\(earned) of \(total) earned")
                    .font(Theme.rounded(.headline, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.maple)
            layout {
                ForEach(Tier.allCases) { tier in
                    let count = achievements.earnedCount(by: player, tier: tier)
                    let pair = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(HStackLayout(spacing: 8))
                        : AnyLayout(VStackLayout(spacing: 4))
                    pair {
                        Text("\(count)")
                            .font(Theme.rounded(.headline, weight: .heavy))
                            .monospacedDigit()
                            .foregroundStyle(Theme.onMedal)
                            .padding(.horizontal, 8)
                            .frame(minWidth: 30, minHeight: 30)
                            .background(tier.color, in: Capsule())
                        Text(tier.name)
                            .font(Theme.rounded(.caption, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(player) has earned \(earned) of \(total) achievements")
        .accessibilityValue(Tier.allCases.map { "\(achievements.earnedCount(by: player, tier: $0)) \($0.name.lowercased())" }.joined(separator: ", "))
    }
}

/// A track's current medal, what the next tier needs, and how far along it is.
private struct TrackRow: View {
    let track: AchievementTrack
    let player: String
    @Environment(AchievementStore.self) private var achievements

    var body: some View {
        let earned = Tier.allCases.filter { achievements.earnedDate(Achievement(track: track, tier: $0), by: player) != nil }
        let next = Tier.allCases.first { !earned.contains($0) }
        MedalRow(icon: track.icon, tier: earned.max()) {
            VStack(alignment: .leading, spacing: 4) {
                Text(track.title)
                    .font(Theme.rounded(.body, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(earned.max().map { "\($0.name) earned" } ?? "Not earned yet")
                    .font(Theme.rounded(.footnote, weight: .semibold))
                    .foregroundStyle(earned.isEmpty ? Theme.inkSoft : Theme.correct)
                if let next {
                    Text("Next, \(next.name.lowercased()): \(track.detail(for: next))")
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                    TierProgress(track: track, tier: next, player: player)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// "340 of 500", for tracks that build up over time.
private struct TierProgress: View {
    let track: AchievementTrack
    let tier: Tier
    let player: String
    @Environment(AchievementStore.self) private var achievements

    var body: some View {
        let target = track.target(for: tier)
        if let total = track.total(in: achievements.stats(for: player)), target > 1 {
            let done = min(total, target)
            ProgressView(value: Double(done), total: Double(target)) {
                EmptyView()
            } currentValueLabel: {
                Text("\(done.formatted()) of \(target.formatted())")
                    .font(Theme.rounded(.footnote, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.inkSoft)
            }
            .tint(Theme.maple)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(done) of \(target) so far")
        }
    }
}

/// All four tiers of one track.
private struct AchievementTrackView: View {
    let track: AchievementTrack
    let player: String
    @Environment(AchievementStore.self) private var achievements

    var body: some View {
        List {
            Section {
                ForEach(Tier.allCases) { tier in
                    let achievement = Achievement(track: track, tier: tier)
                    let date = achievements.earnedDate(achievement, by: player)
                    MedalRow(icon: track.icon, tier: date == nil ? nil : tier) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tier.name)
                                .font(Theme.rounded(.body, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            Text(achievement.detail)
                                .font(Theme.rounded(.subheadline))
                                .foregroundStyle(Theme.inkSoft)
                            if let date {
                                Text("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                                    .font(Theme.rounded(.footnote, weight: .semibold))
                                    .foregroundStyle(Theme.correct)
                            } else {
                                Text("Not earned yet")
                                    .font(Theme.rounded(.footnote, weight: .semibold))
                                    .foregroundStyle(Theme.inkSoft)
                                TierProgress(track: track, tier: tier, player: player)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text(player)
                    .font(Theme.rounded(.headline, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .textCase(nil)
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .readableListWidth()
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle(track.title)
    }
}

/// An achievement that was just earned, on the results screen.
struct NewAchievementRow: View {
    let achievement: Achievement

    var body: some View {
        MedalRow(icon: achievement.track.icon, tier: achievement.tier) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(achievement.track.title) · \(achievement.tier.name)")
                    .font(Theme.rounded(.body, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(achievement.detail)
                    .font(Theme.rounded(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A medal beside its text, or above it at accessibility text sizes.
private struct MedalRow<Content: View>: View {
    let icon: String
    let tier: Tier?
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
        layout {
            Medal(icon: icon, tier: tier)
            content
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A round medal in the tier's colour, or an empty outline when nothing is earned.
/// Decorative: the tier is always written next to it.
private struct Medal: View {
    let icon: String
    let tier: Tier?
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 44

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(tier == nil ? Theme.inkSoft : Theme.onMedal)
            .frame(width: size, height: size)
            .background(tier?.color ?? Theme.paper, in: Circle())
            .overlay(Circle().strokeBorder(tier == nil ? Theme.cardBorder : Theme.onMedal.opacity(0.25), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

extension Tier {
    var color: Color {
        switch self {
        case .bronze: Theme.bronze
        case .silver: Theme.silver
        case .gold: Theme.gold
        case .platinum: Theme.platinum
        }
    }
}
