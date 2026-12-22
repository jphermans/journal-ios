import SwiftUI
import UIKit

struct NotePaperBackground: View {
    let style: NoteBackgroundStyle

    @ScaledMetric(relativeTo: .body) private var lineStep: CGFloat = 30
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Canvas { context, size in
            let ruleColor = contrast == .increased
                ? Color.inkSoft.opacity(0.7)
                : Color.rule.opacity(0.9)

            switch style {
            case .ruled:
                drawHorizontalLines(
                    context: &context,
                    size: size,
                    color: ruleColor
                )

            case .grid:
                drawHorizontalLines(
                    context: &context,
                    size: size,
                    color: ruleColor
                )
                drawVerticalLines(
                    context: &context,
                    size: size,
                    color: ruleColor
                )

            case .dotted:
                drawDots(
                    context: &context,
                    size: size,
                    color: ruleColor
                )

            case .plain:
                break
            }
        }
        .background(Color.surface)
        .accessibilityHidden(true)
    }

    private func drawHorizontalLines(
        context: inout GraphicsContext,
        size: CGSize,
        color: Color
    ) {
        var path = Path()

        for y in stride(
            from: lineStep,
            through: size.height,
            by: lineStep
        ) {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
        }

        context.stroke(path, with: .color(color), lineWidth: 1)
    }

    private func drawVerticalLines(
        context: inout GraphicsContext,
        size: CGSize,
        color: Color
    ) {
        var path = Path()

        for x in stride(
            from: lineStep,
            through: size.width,
            by: lineStep
        ) {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
        }

        context.stroke(path, with: .color(color), lineWidth: 1)
    }

    private func drawDots(
        context: inout GraphicsContext,
        size: CGSize,
        color: Color
    ) {
        let radius: CGFloat = contrast == .increased ? 1.6 : 1.2

        for y in stride(
            from: lineStep,
            through: size.height,
            by: lineStep
        ) {
            for x in stride(
                from: lineStep,
                through: size.width,
                by: lineStep
            ) {
                let rect = CGRect(
                    x: x - radius,
                    y: y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(color)
                )
            }
        }
    }
}

struct PaperWritingField: View {
    @Binding var text: String
    let placeholder: String
    let style: NoteBackgroundStyle

    @ScaledMetric(relativeTo: .body) private var lineStep: CGFloat = 30

    private var additionalLineSpacing: CGFloat {
        let bodyLineHeight = UIFont.preferredFont(
            forTextStyle: .body
        ).lineHeight
        return max(0, lineStep - bodyLineHeight)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            NotePaperBackground(style: style)

            TextField(
                JournalLocalization.localized(placeholder),
                text: $text,
                axis: .vertical
            )
            .font(.journalReading)
            .foregroundStyle(Color.ink)
            .lineSpacing(additionalLineSpacing)
            .lineLimit(7...)
            .textFieldStyle(.plain)
            .padding(.horizontal, Metric.xs)
            .padding(.vertical, Metric.xs)
        }
        .clipShape(
            RoundedRectangle(
                cornerRadius: Metric.chipRadius,
                style: .continuous
            )
        )
        .overlay {
            RoundedRectangle(
                cornerRadius: Metric.chipRadius,
                style: .continuous
            )
            .strokeBorder(Color.rule, lineWidth: 1)
        }
    }
}

struct NotePaperPreview: View {
    let style: NoteBackgroundStyle

    var body: some View {
        NotePaperBackground(style: style)
            .aspectRatio(5, contentMode: .fit)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: Metric.chipRadius,
                    style: .continuous
                )
            )
            .overlay {
                RoundedRectangle(
                    cornerRadius: Metric.chipRadius,
                    style: .continuous
                )
                .strokeBorder(Color.rule, lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}