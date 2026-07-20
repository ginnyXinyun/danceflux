import SwiftUI
import ReframeCore

// MARK: - Screen · 看这段 (spec ②, the core)
//
// A tall dark stage holds the freeze-frame: your skeleton (玫红) with the reference (青绿) laid over
// it and an orange arrow showing where to move. Below, one plain-language tip card with the
// part/type/delta chips, a 5-dot pager, and 下一个 to walk the list. Paging happens in place.

struct ProblemDetailView: View {
    let problems: [MockProblem]
    let startIndex: Int
    var onBack: (() -> Void)?

    @State private var index: Int
    @State private var showSkeleton = true   // spec UI-3: on by default when looking at a problem

    init(problems: [MockProblem], startIndex: Int, onBack: (() -> Void)? = nil) {
        self.problems = problems
        self.startIndex = startIndex
        self.onBack = onBack
        _index = State(initialValue: startIndex)
    }

    private var problem: MockProblem { problems[index] }
    private var isLast: Bool { index >= problems.count - 1 }

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                TopBar(title: "看这段",
                       subtitle: "问题点 \(index + 1) / \(problems.count)",
                       trailing: problem.timecode,
                       onBack: onBack)

                stage
                    .frame(height: 300)
                    .padding(.horizontal, 14)

                tipCard
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Stage

    private var stage: some View {
        ZStack {
            StageBackground()

            if showSkeleton {
                SkeletonComparison(
                    you: problem.youPose,
                    standard: problem.stdPose,
                    highlight: problem.highlightJoint,
                    showStandard: true,
                    showYou: true
                )
                .id(problem.id) // re-render cleanly on page change
            }

            VStack {
                HStack(alignment: .top) {
                    Text("⏸ 定格 \(problem.timecode)")
                        .font(.readout(10))
                        .foregroundStyle(Palette.stageMuted)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.5)))
                    Spacer()
                    Button { showSkeleton.toggle() } label: {
                        Text("骨骼")
                            .font(.readout(10))
                            .foregroundStyle(showSkeleton ? Color(hex: 0x04110F) : Color(hex: 0xC6D2DE))
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Capsule().fill(showSkeleton ? Palette.std : Color.white.opacity(0.08)))
                            .overlay(Capsule().stroke(showSkeleton ? Palette.std : Color.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                legend
            }
            .padding(12)
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            legendItem(color: Palette.you, "你")
            legendItem(color: Palette.std, "标准")
            legendItem(color: Palette.warn, "往这改")
        }
        .font(.readout(10))
        .foregroundStyle(Palette.stageMuted)
    }

    private func legendItem(color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text)
        }
    }

    // MARK: Tip card

    private var tipCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                IndexBadge(number: index + 1, size: 24)
                Text(problem.title).font(.rounded(17, .heavy)).foregroundStyle(Palette.text)
            }
            .padding(.bottom, 8)

            Text(problem.detail)
                .font(.system(size: 15))
                .foregroundStyle(Palette.text)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            // part / type / delta chips.
            HStack(spacing: 6) {
                TagPill(text: problem.bodyPartLabel)
                TagPill(text: problem.point.direction.zh, style: problem.tagStyle)
                if let d = problem.deltaLabel { TagPill(text: d) }
            }
            .padding(.top, 11)

            // pager + 下一个.
            HStack {
                PageDots(count: problems.count, active: index)
                Spacer()
                Button { advance() } label: {
                    HStack(spacing: 6) {
                        Text(isLast ? "回到总览" : "下一个")
                        Image(systemName: isLast ? "checkmark" : "arrow.right")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .font(.rounded(14, .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15).padding(.vertical, 8)
                    .background(Capsule().fill(Palette.text))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 13)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.border, lineWidth: 1)
        )
    }

    private func advance() {
        if isLast {
            onBack?()
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { index += 1 }
        }
    }
}

// MARK: - 5-dot pager

private struct PageDots: View {
    let count: Int
    let active: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == active ? Palette.you : Palette.border)
                    .frame(width: i == active ? 18 : 7, height: 7)
            }
        }
    }
}

#Preview("看这段 · 1") {
    ProblemDetailView(problems: MockData.problems, startIndex: 0, onBack: {})
        .preferredColorScheme(.light)
}

#Preview("看这段 · 4 腿") {
    ProblemDetailView(problems: MockData.problems, startIndex: 3, onBack: {})
        .preferredColorScheme(.light)
}
