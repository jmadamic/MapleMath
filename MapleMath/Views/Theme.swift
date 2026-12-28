import SwiftUI
import UIKit

/// "Sugar shack" palette: warm birch paper, deep bark ink, maple red.
/// Every colour has a light and dark value; text pairs meet WCAG AA.
enum Theme {
    static let paper = dynamic(light: 0xFBF6EC, dark: 0x1B1714)
    static let card = dynamic(light: 0xFFFFFF, dark: 0x27211C)
    /// Hairline borders. With Increase Contrast on they darken to ≥3:1 against paper.
    static let cardBorder = dynamic(light: 0xE8DCC6, dark: 0x3D342C, highLight: 0x8C7660, highDark: 0x8A7B6C)
    static let ink = dynamic(light: 0x2B1D14, dark: 0xF6EEE2)
    static let inkSoft = dynamic(light: 0x6B5646, dark: 0xC2B2A1, highLight: 0x4A3A2E, highDark: 0xE0D3C4)
    /// Maple red. White text on it is 6.5:1 in light mode; dark text on it (7.0:1) in dark mode.
    static let maple = dynamic(light: 0xB3261E, dark: 0xFF7A66)
    static let onMaple = dynamic(light: 0xFFFFFF, dark: 0x1B1714)
    /// Syrup amber, used for the timed mode and the clock.
    static let syrup = dynamic(light: 0x8A4B08, dark: 0xF2B04C)
    static let onSyrup = dynamic(light: 0xFFFFFF, dark: 0x1B1714)
    /// Quiz cards: bark ink with paper text (the highest-contrast pair we have).
    static let quiz = ink
    static let onQuiz = paper
    /// Pine green for mad minute. White on it is 7.6:1; dark text on the dark value is 9:1.
    static let pine = dynamic(light: 0x1F5F4A, dark: 0x6FCFAE)
    static let onPine = dynamic(light: 0xFFFFFF, dark: 0x1B1714)
    static let correct = dynamic(light: 0x1E7A46, dark: 0x5FD38D)
    static let wrong = dynamic(light: 0xB3261E, dark: 0xFF7A66)
    /// Achievement medals: the same in light and dark, always with `onMedal` on top (≥5:1).
    static let bronze = dynamic(light: 0xD08B52, dark: 0xD08B52)
    static let silver = dynamic(light: 0xC3C8D0, dark: 0xC3C8D0)
    static let gold = dynamic(light: 0xF0BE32, dark: 0xF0BE32)
    static let platinum = dynamic(light: 0x8FD6DE, dark: 0x8FD6DE)
    static let onMedal = dynamic(light: 0x2B1D14, dark: 0x2B1D14)
    static let key = dynamic(light: 0xFFFFFF, dark: 0x2F2822)
    static let keyPressed = dynamic(light: 0xF1E6D3, dark: 0x40362D)

    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded, weight: weight)
    }

    private static func dynamic(light: UInt32, dark: UInt32, highLight: UInt32? = nil, highDark: UInt32? = nil) -> Color {
        Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            if traits.accessibilityContrast == .high, let hl = highLight, let hd = highDark {
                return UIColor(hex: isDark ? hd : hl)
            }
            return UIColor(hex: isDark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// White rounded card with a hairline border.
struct CardBackground: ViewModifier {
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.cardBorder, lineWidth: 1))
    }
}

/// Keeps a list in a centred column on wide iPad screens, like Home, while the whole
/// width still scrolls. Narrower screens keep the system margins.
private struct ReadableListWidth: ViewModifier {
    static let maxWidth: CGFloat = 720
    func body(content: Content) -> some View {
        GeometryReader { geo in
            let spare = geo.size.width - Self.maxWidth
            content.contentMargins(.horizontal, spare > 40 ? spare / 2 : nil, for: .scrollContent)
        }
    }
}

extension View {
    func readableListWidth() -> some View { modifier(ReadableListWidth()) }
    func card(radius: CGFloat = 20) -> some View { modifier(CardBackground(radius: radius)) }
}

/// Big filled button that shrinks a touch when pressed (unless Reduce Motion is on).
struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color = Theme.maple
    var foreground: Color = Theme.onMaple
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.rounded(.title3, weight: .bold))
            .foregroundStyle(foreground)
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill.opacity(isEnabled ? 1 : 0.4), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Plain readable time with a short date, e.g. "Dec 4, 2026, 8:15 PM".
extension Date {
    var scoreStamp: String { formatted(date: .abbreviated, time: .shortened) }
}
