import SwiftUI

// MARK: - Flow
//
// 导入 → 分析中 → (NavigationStack) 结果总览 → 看这段. The whole app is locked to `.light`: the
// product palette is fixed and the only darkness is the deliberate stage.

struct RootView: View {
    private enum Phase { case importing, analyzing, results }
    @State private var phase: Phase = .importing

    var body: some View {
        Group {
            switch phase {
            case .importing:
                ImportView(onStart: { phase = .analyzing })
            case .analyzing:
                AnalyzingView(onDone: { phase = .results })
            case .results:
                ResultFlow(onRestart: { phase = .importing })
            }
        }
        .preferredColorScheme(.light)
    }
}

/// The pushable part: overview → detail. Kept in its own `NavigationStack`.
private struct ResultFlow: View {
    var onRestart: () -> Void
    @State private var path: [Int] = []   // holds the tapped problem index while a detail is pushed

    var body: some View {
        NavigationStack(path: $path) {
            ResultOverviewView(
                problems: MockData.problems,
                onOpen: { idx in path.append(idx) },
                onBack: onRestart
            )
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Int.self) { idx in
                ProblemDetailView(
                    problems: MockData.problems,
                    startIndex: idx,
                    onBack: { path.removeLast() }
                )
                .navigationBarBackButtonHidden(true)
                .toolbar(.hidden, for: .navigationBar)
            }
        }
    }
}

#Preview("整体流程") {
    RootView()
}
