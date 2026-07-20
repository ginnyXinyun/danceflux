import SwiftUI

// MARK: - Screen · 分析中
//
// A light, unhurried loading state. Two brand-colored dots drift and overlap — "对帧" (aligning the
// frames) made literal — while a few reassuring status lines tick by. No progress bar anxiety.

struct AnalyzingView: View {
    var onDone: () -> Void

    @State private var animate = false
    @State private var stepIndex = 0

    private let steps = [
        "读取两段视频…",
        "找出每一帧的骨架…",
        "把你和标准对齐…",
        "挑出最该改的几个地方…",
    ]

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()

            VStack(spacing: 30) {
                Spacer()

                // Two drifting dots that keep meeting in the middle.
                ZStack {
                    Circle()
                        .fill(Palette.you)
                        .frame(width: 46, height: 46)
                        .offset(x: animate ? 16 : -22)
                        .blendMode(.multiply)
                    Circle()
                        .fill(Palette.std)
                        .frame(width: 46, height: 46)
                        .offset(x: animate ? -16 : 22)
                        .blendMode(.multiply)
                }
                .frame(height: 80)
                .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: animate)

                VStack(spacing: 6) {
                    Text("正在对帧…")
                        .font(.rounded(22, .bold))
                        .foregroundStyle(Palette.text)
                    Text(steps[stepIndex])
                        .font(.system(size: 14))
                        .foregroundStyle(Palette.muted)
                        .id(stepIndex)
                        .transition(.opacity)
                }

                Spacer()
            }
            .padding(.horizontal, 22)
        }
        .onAppear {
            animate = true
            tick()
        }
    }

    /// Walk the status lines, then hand off to the results.
    private func tick() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation(.easeInOut(duration: 0.3)) {
                if stepIndex < steps.count - 1 {
                    stepIndex += 1
                    tick()
                } else {
                    onDone()
                }
            }
        }
    }
}

#Preview("分析中") {
    AnalyzingView(onDone: {})
        .preferredColorScheme(.light)
}
