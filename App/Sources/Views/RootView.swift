import SwiftUI

// MARK: - Flow
//
// 主页(螺旋选一支) → 导入 → 分析中 → (NavigationStack) 结果总览 → 看这段. The home is a deliberate dark
// stage; everything after it is the bright, `.light`-locked product (its palette is fixed and the
// only darkness there is the playback stage).

struct RootView: View {
    private enum Phase { case home, importing, analyzing, results }
    @State private var phase: Phase = .home

    /// The dance chosen on the home spiral, carried into the flow as the "standard source".
    @State private var selectedDance: String? = nil

    var body: some View {
        Group {
            switch phase {
            case .home:
                HomeView(onPick: { name in
                    selectedDance = name
                    phase = .importing
                }, onUploadOwn: {
                    selectedDance = nil
                    phase = .importing
                })
            case .importing:
                ImportView(standardName: selectedDance, onStart: { phase = .analyzing })
            case .analyzing:
                AnalyzingView(onDone: { phase = .results })
            case .results:
                ResultFlow(onRestart: { phase = .home })
            }
        }
        .preferredColorScheme(phase == .home ? .dark : .light)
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
