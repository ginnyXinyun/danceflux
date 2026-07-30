<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banner-dark.svg">
  <img src="docs/banner-light.svg" alt="Danceflux: compare your take against a reference video and get plain-language notes on exactly what to fix" width="100%">
</picture>

<div align="center">

![Swift](https://img.shields.io/badge/Swift-6.0_tools-16151A?style=flat-square&logo=swift&logoColor=white)
![Platforms](https://img.shields.io/badge/iOS_16+_and_macOS_13+-16151A?style=flat-square&logo=apple&logoColor=white)
![Vision](https://img.shields.io/badge/Vision-body_pose-16151A?style=flat-square)
![On device](https://img.shields.io/badge/analysis-on_device-FF4D5E?style=flat-square)
![Headless](https://img.shields.io/badge/swift_test-no_simulator-16151A?style=flat-square)

</div>

Record yourself doing a move, point Danceflux at the reference video, and get back a short list of
things worth fixing, phrased the way an encouraging teacher would say them rather than as joint-angle
telemetry. The analysis runs on device: Vision for body pose, audio cross-correlation to line the two
takes up in time, and a hand-written phrase bank that turns a classified error into a sentence.

This repository is the **core analysis engine** (`DancefluxCore`), built as a headless Swift Package
so it builds and tests without Xcode's GUI. The SwiftUI app is a separate layer that depends on it,
see [`App/README.md`](App/README.md).

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/flow-dark.svg">
  <img src="docs/flow-light.svg" alt="Two takes, align, diff, coach" width="100%">
</picture>

Every problem is classified along four dimensions, and those four values are the key the phrase bank
is looked up by:

```
error_class | body_part | direction | severity
```

So `amplitude | arm | under | moderate` resolves to something like
*"手臂没抬到该有的高度，再往上抬一截"*. The bank itself is pure data
(`Sources/DancefluxCore/Resources/phrase-bank.json`, 56 entries plus 8 fallbacks); the lookup ladder
lives in code and degrades gracefully rather than failing:

**exact key → nearest severity → direction-preserving fallback → class-level fallback → LLM**

Only the last rung leaves the device, and only for the rare case nothing in the bank fits. The
authoritative spec is in [`docs/phrase-bank/schema.md`](docs/phrase-bank/schema.md).

<details>
<summary>The full pipeline, module by module</summary>

```
 reference video ─┐
                  ├─▶ PoseEstimation (Vision) ─▶ PoseSequence ─┐
 user video ──────┘                                            │
                                                               ▼
                                              Normalization (torso-anchored)
                                                               │
                                                               ▼
                                              MirrorAlignment (fold out L/R mirror)
                                                               │
              reference / user audio ─▶ AudioAlignment ─▶ time offset
                                                               │
                                                               ▼
                                       DiffEngine (per-part diff, then classify)
                                                               │
                                                               ▼
                                        ProblemSelection (top 5 most worth fixing)
                                                               │
                                                               ▼
                              PhraseBank (exact, degrade, generalize, LLM)
                                                               │
                                                               ▼
                                                  annotated ProblemPoints
```

</details>

## Modules

| Module | What it does |
| --- | --- |
| `Models` | `PoseFrame`, `PoseSequence`, `ProblemPoint`, and the four phrase-bank enums |
| `PoseEstimation` | Vision `VNDetectHumanBodyPoseRequest` wrapper: video to `PoseSequence` |
| `Normalization` | Torso-anchored scale and position normalization, pure and testable |
| `MirrorAlignment` | Detects and folds out left/right mirroring |
| `AudioAlignment` | Envelope cross-correlation for the time offset between two takes |
| `DiffEngine` | Per-body-part diff, classified into error class, direction and severity |
| `ProblemSelection` | Ranks and picks the five problems most worth fixing |
| `PhraseBank` | Loads `phrase-bank.json` and runs the lookup and degradation ladder |
| `LLMFallback` | Protocol for the serverless proxy, plus an offline no-op implementation |
| `Pipeline` | `DancefluxPipeline`, wiring the whole thing end to end |

## Build and test

Needs a Swift toolchain, which ships with Xcode, or `xcode-select --install` for the CLI tools alone.

```bash
swift build
swift test
```

macOS is a first-class target on purpose: the engine builds and tests headless, without booting a
simulator.

## Screenshots

<!-- SCREENSHOT SLOT. The SwiftUI app is not built yet, so there is nothing real to show here.
     Once App/ renders the result screen, drop the shot into docs/screenshots/result.png and swap
     the src below. -->

<div align="center">
<img src="https://placehold.co/1200x700/F5F3F0/16151A/png?text=Result+screen%2C+once+the+app+lands" alt="Placeholder for the app result screen" width="100%">
</div>

## Status

- **The core engine is built.** Types and pipeline compile. Normalization, DiffEngine, PhraseBank,
  AudioAlignment and ProblemSelection are covered by unit tests.
- **Heavy DSP and on-device inference are structured but partly unfinished.** The Vision call and the
  audio cross-correlation compile and run, but tuning against real footage is device work that has not
  happened yet.
- **The iOS app has not been started**, it is waiting on design. See [`App/README.md`](App/README.md).

## Next

1. Design the SwiftUI app and add its target, depending on `DancefluxCore`.
2. Calibrate `DiffConfig` thresholds against real reference and user footage.
3. Implement the real `LLMFallbackProvider` against the serverless proxy, keeping the key server side.
4. Flesh out `sequence_timing` and `rhythm` detection, plus elbow and knee flexion angles, in `DiffEngine`.
5. Grow the phrase bank and wire the LLM result caching loop
   ([`docs/phrase-bank/llm-fallback.md`](docs/phrase-bank/llm-fallback.md)).
