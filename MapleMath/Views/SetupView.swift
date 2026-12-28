import SwiftUI

/// Every customisation: which operations, number ranges, times tables,
/// timed-run settings and how answers are given.
struct SetupView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                ForEach(MathOperation.allCases) { op in
                    Toggle(isOn: operationBinding(op)) {
                        Label {
                            Text(op.title)
                        } icon: {
                            Text(op.symbol)
                                .font(Theme.rounded(.title3, weight: .heavy))
                                .foregroundStyle(Theme.maple)
                        }
                    }
                }
            } header: {
                Text("Operations")
            } footer: {
                Text("Turn on more than one to mix them together.")
            }

            if settings.config.operations.contains(.add) {
                Section("Adding") {
                    RangeEditor(range: $settings.config.addRange, limit: 0...100, noun: "Numbers")
                }
            }

            if settings.config.operations.contains(.subtract) {
                Section {
                    RangeEditor(range: $settings.config.subtractRange, limit: 0...100, noun: "Numbers")
                    Toggle("Allow negative answers", isOn: $settings.config.allowNegatives)
                } header: {
                    Text("Taking away")
                } footer: {
                    Text(settings.config.allowNegatives
                         ? "Answers like 3 − 7 = −4 can come up. The keypad gets a ± key."
                         : "The bigger number always comes first, so answers are never below zero.")
                }
            }

            if settings.config.operations.contains(.multiply) {
                Section {
                    TablePicker(tables: $settings.config.tables)
                    RangeEditor(range: $settings.config.multiplierRange, limit: 0...20, noun: "Times")
                } header: {
                    Text("Times tables")
                } footer: {
                    Text("Pick one table (like 9) to drill it, or several to mix. “Times” is what each table is multiplied by.")
                }
            }

            Section {
                Picker("Questions", selection: $settings.config.questionCount) {
                    ForEach(GameConfig.questionCountChoices, id: \.self) { Text("\($0)").tag($0) }
                }
                Picker("Timed: wrong answer adds", selection: $settings.config.penaltySeconds) {
                    ForEach(GameConfig.penaltyChoices, id: \.self) { value in
                        Text(value == 0 ? "Nothing" : "\(GameConfig.formatPenalty(value)) s").tag(value)
                    }
                }
            } header: {
                Text("Timed challenge and quiz")
            } footer: {
                Text("Timed: a wrong answer keeps you on the question and adds time, so guessing doesn't pay. Quiz: one try at each question. Mad minute is always 60 seconds. Each setup has its own leaderboard.")
            }

            Section {
                Toggle("Check answers automatically", isOn: $settings.autoCheck)
            } header: {
                Text("Answering")
            } footer: {
                Text(settings.autoCheck
                     ? "Your answer is checked as soon as you've typed enough digits. Fastest for timed runs."
                     : "Type your answer, then tap Go.")
            }

            Section {
                Toggle(isOn: $settings.voiceEnabled) {
                    Label("Answer by voice", systemImage: "mic.fill")
                }
                if settings.voiceEnabled {
                    Picker("Wait before a miss", selection: $settings.voiceSettleDelay) {
                        Text("Short (0.7 s)").tag(0.7)
                        Text("Normal (1 s)").tag(1.0)
                        Text("Long (1.5 s)").tag(1.5)
                    }
                }
            } header: {
                Text("Voice")
            } footer: {
                Text("Say the answer out loud, like “sixty three”. A right answer counts straight away; a wrong one counts after a short pause, so you can finish saying it. You can still use the keypad.")
            }

            PlayersSection()
        }
        .scrollContentBackground(.hidden)
        .readableListWidth()
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("Customise")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func operationBinding(_ op: MathOperation) -> Binding<Bool> {
        Binding(
            get: { settings.config.operations.contains(op) },
            set: { on in
                if on { settings.config.operations.insert(op) } else { settings.config.operations.remove(op) }
            }
        )
    }
}

/// "From" and "To" steppers for a number range.
private struct RangeEditor: View {
    @Binding var range: NumberRange
    let limit: ClosedRange<Int>
    let noun: String

    var body: some View {
        Stepper(value: lowerBinding, in: limit) {
            LabeledContent("\(noun) from", value: "\(range.closed.lowerBound)")
        }
        .accessibilityValue("\(range.closed.lowerBound)")
        Stepper(value: upperBinding, in: limit) {
            LabeledContent("\(noun) up to", value: "\(range.closed.upperBound)")
        }
        .accessibilityValue("\(range.closed.upperBound)")
    }

    // Keep lower ≤ upper by nudging the other end.
    private var lowerBinding: Binding<Int> {
        Binding(get: { range.closed.lowerBound }, set: { v in
            range = NumberRange(lower: v, upper: max(v, range.closed.upperBound))
        })
    }

    private var upperBinding: Binding<Int> {
        Binding(get: { range.closed.upperBound }, set: { v in
            range = NumberRange(lower: min(v, range.closed.lowerBound), upper: v)
        })
    }
}

/// A 1–12 grid of toggle chips.
private struct TablePicker: View {
    @Binding var tables: Set<Int>
    @ScaledMetric(relativeTo: .body) private var chip: CGFloat = 52

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: chip), spacing: 8)], spacing: 8) {
                ForEach(GameConfig.tableChoices, id: \.self) { n in
                    let on = tables.contains(n)
                    Button {
                        if on { tables.remove(n) } else { tables.insert(n) }
                    } label: {
                        Text("\(n)")
                            .font(Theme.rounded(.title3, weight: .bold))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(on ? Theme.onMaple : Theme.ink)
                            .background(on ? Theme.maple : Theme.key, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(on ? .clear : Theme.cardBorder))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(n) times table")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack {
                Button("All") { tables = Set(GameConfig.tableChoices) }
                Spacer()
                Button("Clear") { tables = [] }
            }
            .buttonStyle(.borderless)
            .font(Theme.rounded(.subheadline, weight: .semibold))
            if tables.isEmpty {
                Text("Pick at least one table.")
                    .font(Theme.rounded(.footnote, weight: .medium))
                    .foregroundStyle(Theme.wrong)
            }
        }
        .padding(.vertical, 6)
    }
}

/// Who's playing: pick the current player, add new ones, swipe to remove.
private struct PlayersSection: View {
    @Environment(AppSettings.self) private var settings
    @State private var newName = ""

    var body: some View {
        Section {
            ForEach(settings.players, id: \.self) { name in
                Button {
                    settings.playerName = name
                } label: {
                    HStack {
                        Text(name).foregroundStyle(Theme.ink)
                        Spacer()
                        if name == settings.playerName {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Theme.maple)
                        }
                    }
                }
                .accessibilityAddTraits(name == settings.playerName ? .isSelected : [])
                .accessibilityHint("Makes \(name) the current player")
            }
            .onDelete { offsets in
                for name in offsets.map({ settings.players[$0] }) { settings.removePlayer(name) }
            }
            HStack {
                TextField("Add a player", text: $newName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            Text("Players")
        } footer: {
            Text("Each time on a leaderboard shows who set it. Removing a player keeps their times. Everything is saved on this device only.")
        }
    }

    private func add() {
        settings.addPlayer(newName)
        newName = ""
    }
}
