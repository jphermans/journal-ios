import SwiftUI

#if canImport(Lottie)
import Lottie
#endif

struct SplashView: View {
    var duration: TimeInterval = 2.5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var progress: CGFloat = 0

    private var isRevealed: Bool { revealed || reduceMotion }

    private var todayText: String {
        Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()

            ScrollView {
                VStack(spacing: Metric.l) {
                    artwork
                        .frame(maxWidth: 340)

                    wordmark
                    progressBar
                }
                .padding(.horizontal, Metric.l)
                .padding(.vertical, Metric.xl)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical, alignment: .center)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear {
            revealed = true
            if reduceMotion {
                progress = 1
            } else {
                withAnimation(.linear(duration: duration)) {
                    progress = 1
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Journal is opening")
    }

    @ViewBuilder
    private var artwork: some View {
        #if canImport(Lottie)
        if let animation = LottieAnimation.named("JournalSplash") {
            LottieView(animation: animation)
                .looping()
                .frame(maxWidth: 300)
                .accessibilityHidden(true)
        } else {
            JournalPageArt(revealed: isRevealed)
        }
        #else
        JournalPageArt(revealed: isRevealed)
        #endif
    }

    private var wordmark: some View {
        VStack(spacing: Metric.xs) {
            Text("Journal")
                .font(.journalDisplay)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text("A private page for today")
                .font(.journalBody)
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(todayText)
                .font(.journalCaption)
                .foregroundStyle(Color.inkSoft)
        }
        .opacity(isRevealed ? 1 : 0)
        .offset(y: isRevealed ? 0 : 12)
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.95),
            value: revealed
        )
    }

    private var progressBar: some View {
        Capsule()
            .fill(Color.rule.opacity(0.6))
            .frame(width: 96, height: 3)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(Color.accent)
                    .scaleEffect(x: progress, anchor: .leading)
            }
            .accessibilityHidden(true)
    }
}

private struct JournalPageArt: View {
    let revealed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Metric.s) {
            Capsule()
                .fill(Color.ink.opacity(0.45))
                .frame(height: 12)
                .scaleEffect(x: revealed ? 0.42 : 0, anchor: .leading)
                .animation(.easeOut(duration: 0.4).delay(0.1), value: revealed)

            writingLine
            ruledLine(fraction: 1, delay: 0.6)
            ruledLine(fraction: 0.68, delay: 0.7)
        }
        .padding(Metric.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(pageBackground)
        .accessibilityHidden(true)
    }

    private var writingLine: some View {
        VStack(alignment: .leading, spacing: Metric.xs) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.rule.opacity(0.5))
                    .frame(height: 10)

                Capsule()
                    .fill(Color.accent)
                    .frame(height: 10)
                    .scaleEffect(x: revealed ? 0.94 : 0, anchor: .leading)
                    .animation(.easeInOut(duration: 1).delay(0.3), value: revealed)
            }

            GeometryReader { proxy in
                Image(systemName: "pencil.tip")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.ink.opacity(0.8))
                    .rotationEffect(.degrees(-14))
                    .offset(x: revealed ? max(proxy.size.width - 22, 0) : 0)
                    .animation(.easeInOut(duration: 1).delay(0.3), value: revealed)
            }
            .frame(height: 18)
        }
    }

    private func ruledLine(fraction: CGFloat, delay: Double) -> some View {
        Capsule()
            .fill(Color.rule.opacity(0.55))
            .frame(height: 9)
            .scaleEffect(x: revealed ? fraction : 0, anchor: .leading)
            .animation(.easeOut(duration: 0.45).delay(delay), value: revealed)
    }

    private var pageBackground: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                .fill(Color.surface)

            BookmarkShape()
                .fill(Color.seal)
                .frame(width: 20, height: 58)
                .padding(.trailing, Metric.m)
                .offset(y: revealed ? 0 : -70)
                .animation(
                    .spring(response: 0.55, dampingFraction: 0.68).delay(0.95),
                    value: revealed
                )

            RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
                .strokeBorder(Color.rule, lineWidth: 1)
        }
        .clipShape(
            RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous)
        )
        .shadow(color: Color.ink.opacity(0.07), radius: 14, x: 0, y: 8)
    }
}

private struct BookmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.3))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}