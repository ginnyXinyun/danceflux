# Danceflux

Compare your dance take against a reference video and get **plain-language coaching tips** on exactly
what to fix — frame-aligned, no jargon, like an encouraging dance teacher.

This repo currently contains the **core analysis engine** (`DancefluxCore`), built as a headless Swift
Package so it can `swift build` / `swift test` without Xcode's GUI. The iOS SwiftUI app is a separate,
still-to-be-designed layer that will depend on this package (see `App/README.md`).

## Pipeline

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
                                       DiffEngine (per-part diff → classify)
                                                               │
                                                               ▼
                                        ProblemSelection (Top-5 most worth fixing)
                                                               │
                                                               ▼
                              PhraseBank (exact → degrade → generalize → LLM)
                                                               │
                                                               ▼
                                    annotated ProblemPoints  ──▶  (LLMFallback for the 1 complex case)
```

Each problem is classified along four dimensions the phrase bank is keyed on:

```
error_class | body_part | direction | severity
```

(e.g. `amplitude|arm|under|moderate` → "手臂没抬到该有的高度，再往上抬一截…"). The phrase bank is pure
data (`Sources/DancefluxCore/Resources/phrase-bank.json`, 56 entries + 8 fallbacks); the lookup ladder
lives in code and degrades gracefully: **exact key → nearest severity → direction-preserving fallback
→ class-level fallback → LLM**. See `docs/phrase-bank/schema.md` for the authoritative spec.

## Modules (`Sources/DancefluxCore`)

| Module | What it does |
|---|---|
| `Models` | `PoseFrame` / `PoseSequence` / `ProblemPoint` + the four phrase-bank enums |
| `PoseEstimation` | Vision `VNDetectHumanBodyPoseRequest` wrapper: video → `PoseSequence` |
| `Normalization` | Torso-anchored scale/position normalization (pure, testable) |
| `MirrorAlignment` | Detect & fold out left/right mirroring |
| `AudioAlignment` | Envelope cross-correlation → time offset between two takes |
| `DiffEngine` | Per-body-part diff → classify into (error_class, direction, severity); thresholds in `DiffConfig` |
| `ProblemSelection` | Rank & pick the Top-5 problems |
| `PhraseBank` | Load `phrase-bank.json` + the lookup/degradation algorithm |
| `LLMFallback` | Protocol for the serverless proxy + an offline no-op implementation |
| `Pipeline` | `DancefluxPipeline` — wires the whole thing end to end |

## Build & test

Requires a Swift toolchain (comes with Xcode, or `xcode-select --install` for the CLI tools).

```sh
cd danceflux
swift build
swift test
```

## Status

- ✅ **Backend core (`DancefluxCore`) is built** — types + pipeline compile; Normalization, DiffEngine,
  PhraseBank, AudioAlignment, ProblemSelection covered by unit tests.
- 🚧 **Heavy DSP / on-device inference** are structured but partly TODO: the Vision call and audio
  cross-correlation compile and run, but real-video / real-audio tuning is left for device testing.
- ⏳ **iOS app UI** — not started; waiting on design (`App/README.md`).

## Next steps

1. Design the SwiftUI app and add its target (depends on `DancefluxCore`).
2. Calibrate `DiffConfig` thresholds against real reference/user footage.
3. Implement the real `LLMFallbackProvider` against the serverless proxy (key stays server-side).
4. Flesh out `sequence_timing` / `rhythm` detection and elbow/knee flexion angles in `DiffEngine`.
5. Expand the phrase bank; wire the LLM result-caching / write-back loop (`docs/phrase-bank/llm-fallback.md`).
