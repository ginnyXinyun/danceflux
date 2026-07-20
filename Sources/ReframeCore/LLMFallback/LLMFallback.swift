import Foundation

/// The structured input handed to the LLM fallback layer. Note: only pre-computed numeric summaries
/// plus local candidates are sent — never the raw video (docs/phrase-bank/llm-fallback.md §2).
public struct LLMRequest: Codable, Sendable {
    public struct Issue: Codable, Sendable {
        public var errorClass: ErrorClass
        public var bodyPart: BodyPart
        public var direction: Direction
        public var severity: Severity
        /// Human-readable numeric detail (e.g. "上身多关节整体偏移大，腰-髋相对错动小 → 手代腰发力").
        public var detail: String
        /// The best phrase the local bank could offer for this issue, if any.
        public var localCandidate: String?

        public init(errorClass: ErrorClass, bodyPart: BodyPart, direction: Direction, severity: Severity, detail: String, localCandidate: String? = nil) {
            self.errorClass = errorClass
            self.bodyPart = bodyPart
            self.direction = direction
            self.severity = severity
            self.detail = detail
            self.localCandidate = localCandidate
        }
    }

    public struct Section: Codable, Sendable {
        public var startS: Double
        public var endS: Double
        public var beat: String?
        public init(startS: Double, endS: Double, beat: String? = nil) {
            self.startS = startS
            self.endS = endS
            self.beat = beat
        }
    }

    public var topIssues: [Issue]
    public var section: Section?
    public var note2DOnly: String

    public init(topIssues: [Issue], section: Section? = nil, note2DOnly: String = "仅2D大关节，无手指/表情/发力质感") {
        self.topIssues = topIssues
        self.section = section
        self.note2DOnly = note2DOnly
    }
}

/// The LLM's constrained response (llm-fallback.md §3). If the model isn't confident it returns
/// `useLocal = true` and the app falls back to the local candidate.
public struct LLMResponse: Codable, Sendable {
    public var tip: String
    public var useLocal: Bool

    public init(tip: String, useLocal: Bool) {
        self.tip = tip
        self.useLocal = useLocal
    }

    /// The "no opinion, use the local bank" response.
    public static let deferToLocal = LLMResponse(tip: "", useLocal: true)
}

/// Abstraction over the serverless proxy that generates a synthesized tip for complex cases.
///
/// IMPORTANT: implementations must talk to a serverless proxy — the app must never embed an API key
/// or call a model provider directly.
public protocol LLMFallbackProvider: Sendable {
    func generateTip(_ request: LLMRequest) async throws -> LLMResponse
}

/// A no-op provider that makes no network request and always defers to the local bank.
/// This is the default so the engine builds/tests fully offline; swap in a real proxy client later.
public struct NoopLLMFallback: LLMFallbackProvider {
    public init() {}
    public func generateTip(_ request: LLMRequest) async throws -> LLMResponse {
        // Deliberately does nothing over the network. TODO: replace with a serverless-proxy client
        // (POST the request JSON to your endpoint; the key lives server-side, never in the app).
        .deferToLocal
    }
}

/// Decides which problems are "complex" enough to warrant the LLM (llm-fallback.md §1).
/// Budget: at most one LLM call per comparison, for the single most-complex top problem.
public enum LLMFallbackPolicy {

    /// Returns the single problem to escalate, if any. Heuristic (conservative): escalate when a
    /// top-3 problem could only be answered by the coarsest `class|*|*|*` fallback, or when 3+ of
    /// the top problems are tightly related (same body region). TODO: multi-joint coupling detection.
    public static func problemToEscalate(top problems: [ProblemPoint], matches: [PhraseMatch]) -> Int? {
        guard problems.count == matches.count else { return nil }
        // Only the most coarsely-matched, high-ranked problem is worth a call.
        for i in 0..<min(3, problems.count) {
            let m = matches[i]
            if m.needsLLM { return i }
            if m.tier == .partGeneralized, (m.matchedKey?.hasSuffix("*|*|*") ?? false) {
                return i
            }
        }
        return nil
    }
}
