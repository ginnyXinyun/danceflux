import SwiftUI
import ReframeCore

// MARK: - Screen · 结果总览 (spec ①)
//
// Dark stage on top (playback + timeline with the 5 rose problem markers + 你/标准 chip + a 骨骼
// toggle), then the "最该改的地方" Top-5 list. Every card taps through to 看这段.

struct ResultOverviewView: View {
    let problems: [MockProblem]
    var onOpen: (Int) -> Void
    var onBack: (() -> Void)?

    @State private var showSkeleton = false          // spec UI-3: off by default here
    @State private var showingYou = true             // 你 / 标准

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                TopBar(title: MockData.sessionTitle,
                       subtitle: MockData.sessionSubtitle,
                       trailing: "结果",
                       onBack: onBack)

                ScrollView {
                    VStack(spacing: 0) {
                        stage
                            .frame(height: 200)
                            .padding(.horizontal, 14)
                            .padding(.top, 4)

                        listHeader
                        cards
                    }
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: Stage

    private var stage: some View {
        ZStack {
            StageBackground()

            // "Video" content: a faint reference silhouette when the skeleton is toggled on.
            if showSkeleton, let hero = problems.first {
                SkeletonComparison(
                    you: showingYou ? hero.youPose : hero.stdPose,
                    standard: hero.stdPose,
                    highlight: hero.highlightJoint,
                    showStandard: false,
                    showYou: true
                )
                .opacity(0.9)
            } else {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white.opacity(0.16))
            }

            VStack {
                // Top row: timecode + 骨骼 toggle.
                HStack(alignment: .top) {
                    HStack(spacing: 5) {
                        Circle().fill(Palette.you).frame(width: 6, height: 6)
                        Text("\(Fmt.time(MockData.duration * MockData.playhead)) / \(Fmt.time(MockData.duration))")
                            .font(.readout(10))
                            .foregroundStyle(Palette.stageMuted)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color.black.opacity(0.5)))

                    Spacer()

                    StageToggleButton(title: "骨骼", on: showSkeleton) {
                        showSkeleton.toggle()
                    }
                }

                Spacer()

                // Bottom: 你/标准 pill, then the timeline.
                HStack {
                    YouStdPill(showingYou: $showingYou)
                    Spacer()
                }
                .padding(.bottom, 8)

                Timeline(markers: problems.map(\.timelinePosition), playhead: MockData.playhead)
            }
            .padding(12)
        }
    }

    // MARK: List

    private var listHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("最该改的地方").font(.rounded(18, .heavy)).foregroundStyle(Palette.text)
            Text("\(problems.count)")
                .font(.readout(11))
                .foregroundStyle(Palette.you)
                .padding(.horizontal, 9).padding(.vertical, 2)
                .background(Capsule().fill(Palette.youSoft))
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 6)
    }

    private var cards: some View {
        VStack(spacing: 9) {
            ForEach(Array(problems.enumerated()), id: \.element.id) { idx, p in
                Button { onOpen(idx) } label: {
                    ProblemRow(index: idx + 1, problem: p)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
    }
}

// MARK: - One Top-5 row

private struct ProblemRow: View {
    let index: Int
    let problem: MockProblem

    var body: some View {
        HStack(spacing: 11) {
            IndexBadge(number: index)
            ThumbMark(problem: problem)

            VStack(alignment: .leading, spacing: 5) {
                Text(problem.title)
                    .font(.rounded(15, .semibold))
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 5) {
                    TagPill(text: problem.bodyPartLabel)
                    TagPill(text: problem.categoryTag, style: problem.tagStyle)
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 3) {
                Text("看这段").font(.readout(10))
                Image(systemName: "play.fill").font(.system(size: 8))
            }
            .foregroundStyle(Palette.you)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Palette.border, lineWidth: 1)
        )
    }
}

// MARK: - Stage widgets

private struct StageToggleButton: View {
    let title: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.readout(10))
                .foregroundStyle(on ? Color(hex: 0x04110F) : Color(hex: 0xC6D2DE))
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(
                    Capsule().fill(on ? Palette.std : Color.white.opacity(0.08))
                )
                .overlay(
                    Capsule().stroke(on ? Palette.std : Color.white.opacity(0.14), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct YouStdPill: View {
    @Binding var showingYou: Bool

    var body: some View {
        HStack(spacing: 0) {
            segment("你", active: showingYou, activeColor: Palette.you, activeText: Color(hex: 0x210910)) {
                showingYou = true
            }
            segment("标准", active: !showingYou, activeColor: Palette.std, activeText: Color(hex: 0x04110F)) {
                showingYou = false
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.white.opacity(0.1)))
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func segment(_ label: String, active: Bool, activeColor: Color, activeText: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.readout(10, active ? .semibold : .regular))
                .foregroundStyle(active ? activeText : Color(hex: 0xCDD8E3))
                .padding(.horizontal, 11).padding(.vertical, 3)
                .background(Capsule().fill(active ? activeColor : .clear))
        }
        .buttonStyle(.plain)
    }
}

/// The scrubber track with the 5 rose problem markers, a rose fill, and a white knob.
private struct Timeline: View {
    let markers: [Double]
    let playhead: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14)).frame(height: 5)
                Capsule()
                    .fill(LinearGradient(colors: [Palette.you, Color(hex: 0xFF8AA0)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: w * playhead, height: 5)

                ForEach(markers.indices, id: \.self) { i in
                    Circle()
                        .fill(Palette.you)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(Color(hex: 0x0D1015).opacity(0.9), lineWidth: 3))
                        .position(x: w * markers[i], y: 2.5)
                }

                Circle()
                    .fill(.white)
                    .frame(width: 15, height: 15)
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                    .position(x: w * playhead, y: 2.5)
            }
            .frame(height: 15)
        }
        .frame(height: 15)
    }
}

#Preview("结果总览") {
    ResultOverviewView(problems: MockData.problems, onOpen: { _ in }, onBack: {})
        .preferredColorScheme(.light)
}
