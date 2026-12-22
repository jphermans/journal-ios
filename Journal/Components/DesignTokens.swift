import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
}

extension Color {
    static let paper = Color(light: 0xF7F2E8, dark: 0x121215)
    static let surface = Color(light: 0xFFFDF7, dark: 0x1D1D21)
    static let ink = Color(light: 0x1C1B1F, dark: 0xF2EEE6)
    static let inkSoft = Color(light: 0x625E56, dark: 0xA9A49C)
    static let rule = Color(light: 0xE2DACB, dark: 0x2C2C31)
    static let accent = Color(light: 0x2B4A72, dark: 0x9DB9E8)
    static let seal = Color(light: 0xA64A32, dark: 0xE6917A)
    static let moss = Color(light: 0x3D6A56, dark: 0x89C2A8)
}

extension Mood {
    var tint: Color {
        switch self {
        case .grateful: return .seal
        case .steady: return .moss
        case .curious: return .accent
        case .energized: return .seal
        case .tired: return .accent
        case .heavy: return .inkSoft
        }
    }
}

extension Font {
    static let journalDisplay = Font.system(
        .largeTitle,
        design: .serif,
        weight: .semibold
    )
    static let journalTitle = Font.system(
        .title2,
        design: .serif,
        weight: .semibold
    )
    static let journalHeading = Font.system(
        .headline,
        design: .serif,
        weight: .semibold
    )
    static let journalBody = Font.system(.body)
    static let journalReading = Font.system(.body, design: .serif)
    static let journalCaption = Font.system(.caption, weight: .medium)
}

enum Metric {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let s: CGFloat = 12
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let cardRadius: CGFloat = 14
    static let chipRadius: CGFloat = 10
}

struct PaperCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(Metric.m)
            .background(
                Color.surface,
                in: RoundedRectangle(
                    cornerRadius: Metric.cardRadius,
                    style: .continuous
                )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: Metric.cardRadius,
                    style: .continuous
                )
                .strokeBorder(Color.rule, lineWidth: 1)
            )
    }
}

extension View {
    func paperCard() -> some View {
        modifier(PaperCard())
    }
}

struct SectionCard<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperCard()
    }
}

struct StampBadge: View {
    let mood: Mood
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: mood.symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(mood.tint)
            .frame(width: size, height: size)
            .background(
                mood.tint.opacity(0.12),
                in: RoundedRectangle(
                    cornerRadius: size * 0.3,
                    style: .continuous
                )
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: size * 0.3,
                    style: .continuous
                )
                .strokeBorder(mood.tint.opacity(0.35), lineWidth: 1)
            )
            .accessibilityHidden(true)
    }
}

struct MoodChip: View {
    let mood: Mood
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Metric.xxs) {
                Image(systemName: mood.symbol)
                    .font(.footnote.weight(.semibold))
                Text(mood.label)
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(isSelected ? Color.paper : Color.ink)
            .padding(.horizontal, Metric.s)
            .frame(minHeight: 44)
            .background(
                Capsule().fill(isSelected ? mood.tint : Color.surface)
            )
            .overlay(
                Capsule().strokeBorder(
                    isSelected ? Color.clear : Color.rule,
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(
            JournalLocalization.format(
                "accessibility.mood",
                mood.label
            )
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}