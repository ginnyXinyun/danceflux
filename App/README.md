# Danceflux iOS App (SwiftUI UI)

The SwiftUI app target for Danceflux. It depends on the local `DancefluxCore` Swift Package (the
analysis engine in `../Sources/DancefluxCore`) and renders the flow from the visual spec:

```
导入  →  分析中  →  结果总览 (①)  →  看这段 / 问题点 (②)
```

Design language (from the visual spec): bright, airy, rounded/casual — with one deliberately **dark
"stage"** for video playback / freeze-frames. Brand pair 你=#FF5A79 (玫红) / 标准=#0FBEA6 (青绿),
warn=#F4A020. No score anywhere — only "最该改的地方" and how to fix them.

## Open & build in Xcode

The project is generated with [XcodeGen](https://github.com/yonyz/XcodeGen) from `../project.yml`:

```sh
brew install xcodegen          # once
cd ..                          # repo root (where project.yml + Package.swift live)
xcodegen generate              # writes Danceflux.xcodeproj
open Danceflux.xcodeproj
```

Pick the **Danceflux** scheme + any iOS Simulator and run. Every screen also has `#Preview`s, so you can
work entirely in the Xcode canvas.

> The generated `Danceflux.xcodeproj` is committed for convenience, but `project.yml` is the source of
> truth — re-run `xcodegen generate` after adding files.

## Layout

```
App/Sources/
  DancefluxApp.swift            @main entry → RootView
  DesignSystem/Theme.swift    Palette, fonts (.rounded / .monospaced), StageBackground, TagPill, TopBar…
  Models/
    DisplayLabels.swift       DancefluxCore enums → plain-language Chinese labels + tag styling
    Skeleton.swift            bone topology + hand-authored sample poses (real PoseFrame/JointName)
    MockData.swift            5 real ProblemPoints + per-problem freeze-frame poses (the sample session)
  Components/SkeletonCanvas.swift   the Canvas freeze-frame overlay (你 vs 标准 + orange "fix" arrow) + list thumbnails
  Views/
    RootView.swift            flow state machine + NavigationStack
    ImportView.swift          导入 · two PhotosPickers + 开始分析
    AnalyzingView.swift       分析中 · light loading animation
    ResultOverviewView.swift  结果总览 (①) · dark stage + timeline + Top-5 list
    ProblemDetailView.swift   看这段 (②) · freeze-frame comparison + tip card + 5-dot pager
```

## Mock vs. real data

The UI is driven by `MockData` — genuine `DancefluxCore.ProblemPoint`s plus hand-authored skeleton
coordinates — so every screen renders "full of data" without a real video. Wiring in the real
pipeline later means running `DancefluxPipeline.analyze(reference:user:)` and feeding its
`AnalysisResult.problems` (plus per-frame poses from `PoseEstimation`) into `MockProblem`.

> No `Assets.xcassets` is committed yet: add an AppIcon + AccentColor in Xcode. The UI uses explicit
> `Palette` colors, so nothing depends on an asset catalog.
