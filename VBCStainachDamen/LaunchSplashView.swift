import SwiftUI

/// Intro animation on a cold start: the ball spins in, rings pulse out, the name appears letter by letter,
/// then the whole screen fades into the app. With "Reduce Motion" it is a short fade only.
struct LaunchSplashView: View {
    var onFinish: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var ballIn = false
    @State private var rings = false
    @State private var textIn = false
    @State private var taglineIn = false
    @State private var leaving = false

    private let title = Array("VolleyPulse")

    var body: some View {
        ZStack {
            LinearGradient(colors: [palette.primary, palette.secondary, palette.accent],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            RadialGradient(colors: [.white.opacity(0.35), .clear], center: .top, startRadius: 0, endRadius: 520)
                .ignoresSafeArea()

            VStack(spacing: 26) {
                ZStack {
                    ForEach(0..<2, id: \.self) { index in
                        Circle()
                            .strokeBorder(.white.opacity(0.55), lineWidth: 2)
                            .frame(width: 110, height: 110)
                            .scaleEffect(rings ? 2.6 : 0.8)
                            .opacity(rings ? 0 : 0.8)
                            .animation(ringAnimation(index), value: rings)
                    }
                    Circle()
                        .fill(.white.opacity(0.2))
                        .frame(width: 118, height: 118)
                        .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5))
                    Image(systemName: "volleyball.fill")
                        .font(.system(size: 60, weight: .semibold))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(ballIn ? 0 : -220))
                }
                .scaleEffect(ballIn ? 1 : 0.3)
                .opacity(ballIn ? 1 : 0)

                HStack(spacing: 0) {
                    ForEach(Array(title.enumerated()), id: \.offset) { index, letter in
                        Text(String(letter))
                            .font(.system(size: 44, weight: .heavy, design: .rounded))
                            .opacity(textIn ? 1 : 0)
                            .offset(y: textIn ? 0 : 22)
                            .animation(letterAnimation(index), value: textIn)
                    }
                }

                Text("Alle Spiele. Alle Teams.")
                    .font(.subheadline.weight(.semibold))
                    .tracking(1.2)
                    .opacity(taglineIn ? 0.9 : 0)
                    .offset(y: taglineIn ? 0 : 8)
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        }
        .opacity(leaving ? 0 : 1)
        .scaleEffect(leaving ? 1.08 : 1)
        .task { await run() }
    }

    private func ringAnimation(_ index: Int) -> Animation? {
        if reduceMotion { return nil }
        return Animation.easeOut(duration: 1.5).repeatForever(autoreverses: false).delay(Double(index) * 0.55)
    }

    private func letterAnimation(_ index: Int) -> Animation? {
        if reduceMotion { return nil }
        return Animation.spring(response: 0.5, dampingFraction: 0.7).delay(Double(index) * 0.05)
    }

    private func run() async {
        if reduceMotion {
            ballIn = true
            textIn = true
            taglineIn = true
            try? await Task.sleep(nanoseconds: 500_000_000)
            withAnimation(.easeOut(duration: 0.3)) { leaving = true }
            try? await Task.sleep(nanoseconds: 300_000_000)
            onFinish()
            return
        }
        withAnimation(.spring(response: 0.9, dampingFraction: 0.62)) { ballIn = true }
        rings = true
        try? await Task.sleep(nanoseconds: 450_000_000)
        textIn = true
        try? await Task.sleep(nanoseconds: 500_000_000)
        withAnimation(.easeOut(duration: 0.5)) { taglineIn = true }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        withAnimation(.easeIn(duration: 0.45)) { leaving = true }
        try? await Task.sleep(nanoseconds: 450_000_000)
        onFinish()
    }
}
