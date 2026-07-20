# Reframe iOS App (UI) — placeholder

The SwiftUI app target is **not built yet** — it will be added once the UI design is finalized.

When it lands, the app will:

- Depend on the `ReframeCore` Swift Package (the analysis engine in `../Sources/ReframeCore`).
- Let the user pick a **reference** dance video and their **own** attempt.
- Run the core pipeline (`ReframePipeline`) to get the ranked, phrase-annotated `ProblemPoint`s.
- Render the Top-5 coaching tips over a synced side-by-side / overlay playback.
- Optionally call the serverless LLM-fallback proxy for the one "complex" problem the engine flags
  (via `LLMFallbackProvider`) — the app never embeds an API key.

Nothing here yet on purpose. See the repo root `README.md` for the current backend status.
