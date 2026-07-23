import SwiftUI

// MARK: - Flow
//
// 主页(螺旋选一支) → 导入 → 分析中 → (NavigationStack) 结果总览 → 看这段. The whole app is one bright,
// `.light`-locked product; the only dark surface anywhere is the playback "stage" on the result screens.

struct RootView: View {
    private enum Phase { case home, importing, analyzing, results }
    @State private var phase: Phase

    /// The dance chosen on the home spiral, carried into the flow as the "standard source".
    @State private var selectedDance: String?

    /// Debug-only: start the result flow already pushed into 看这段.
    private let startDetail: Bool

    init() {
        // Debug-only deep-link so each screen can be screenshotted without tapping through the flow:
        //   xcrun simctl launch --setenv REFRAME_START=import|analyze|result|detail <udid> <bundle-id>
        // With no variable set, the app starts normally on 主页.
        let env = ProcessInfo.processInfo.environment["REFRAME_START"]
        switch env {
        case "import":
            _phase = State(initialValue: .importing); _selectedDance = State(initialValue: "APT.")
        case "analyze":
            _phase = State(initialValue: .analyzing); _selectedDance = State(initialValue: nil)
        case "result", "detail":
            _phase = State(initialValue: .results); _selectedDance = State(initialValue: nil)
        default:
            _phase = State(initialValue: .home); _selectedDance = State(initialValue: nil)
        }
        startDetail = (env == "detail")
    }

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
                ResultFlow(onRestart: { phase = .home }, startDetail: startDetail)
            }
        }
        .preferredColorScheme(.light)
    }
}

/// The pushable part: overview → detail. Kept in its own `NavigationStack`.
private struct ResultFlow: View {
    var onRestart: () -> Void
    var startDetail: Bool
    @State private var path: [Int]   // holds the tapped problem index while a detail is pushed

    init(onRestart: @escaping () -> Void, startDetail: Bool = false) {
        self.onRestart = onRestart
        self.startDetail = startDetail
        _path = State(initialValue: startDetail ? [0] : [])
    }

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
