import SwiftUI

/// Big-key number pad. Keys grow on iPad and with larger text sizes.
struct KeypadView: View {
    let showsSign: Bool
    let showsGo: Bool
    let canGo: Bool
    let onDigit: (Int) -> Void
    let onBackspace: () -> Void
    let onSign: () -> Void
    let onGo: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .title) private var baseHeight: CGFloat = 64

    private var keyHeight: CGFloat { sizeClass == .regular ? max(baseHeight, 84) : baseHeight }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
        VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(1...9, id: \.self) { n in digitKey(n) }
                if showsSign {
                    KeyButton(height: keyHeight, action: onSign) {
                        Text("±").font(.system(size: 30, weight: .bold, design: .rounded))
                    }
                    .accessibilityLabel("Make negative")
                } else {
                    Color.clear.frame(height: keyHeight).accessibilityHidden(true)
                }
                digitKey(0)
                KeyButton(height: keyHeight, action: onBackspace) {
                    Image(systemName: "delete.left").font(.system(size: 26, weight: .semibold))
                }
                .accessibilityLabel("Delete")
            }
            if showsGo {
                Button("Go", action: onGo)
                    .buttonStyle(ChunkyButtonStyle())
                    .disabled(!canGo)
            }
        }
    }

    private func digitKey(_ n: Int) -> some View {
        KeyButton(height: keyHeight) { onDigit(n) } label: {
            Text("\(n)")
                .font(.system(size: sizeClass == .regular ? 40 : 32, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .accessibilityLabel("\(n)")
    }
}

private struct KeyButton<Label: View>: View {
    let height: CGFloat
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button(action: action) {
            label()
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: height)
                .contentShape(Rectangle())
        }
        .buttonStyle(KeyStyle())
    }
}

private struct KeyStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Theme.keyPressed : Theme.key, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.cardBorder))
            .shadow(color: .black.opacity(configuration.isPressed ? 0 : 0.06), radius: 0, x: 0, y: 3)
            .offset(y: configuration.isPressed && !reduceMotion ? 2 : 0)
    }
}
