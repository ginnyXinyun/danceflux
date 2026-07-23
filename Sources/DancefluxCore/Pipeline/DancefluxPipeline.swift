import Foundation

/// End-to-end analysis pipeline: two pose sequences (and optionally their audio) in, a ranked list
/// of annotated `ProblemPoint`s out.
///
/// Stages (the "backend" of Danceflux):
///   normalize → mirror-align → (audio-align) → diff → select Top-5 → phrase-annotate → (LLM flag)
///
/// The local portion is fully synchronous and offline. LLM escalation is surfaced as a flag +
/// helper (`buildLLMRequest`) so the UI/app layer can decide whether/when to call the proxy.
public struct DancefluxPipeline {

    public var config: DiffConfig
    public let phraseBank: PhraseBank

    public init(phraseBank: PhraseBank, config: DiffConfig = .default) {
        self.phraseBank = phraseBank
        self.config = config
    }

    /// Convenience initializer using the bundled phrase bank.
    public static func withDefaultPhraseBank(config: DiffConfig = .default) throws -> DancefluxPipeline {
        DancefluxPipeline(phraseBank: try PhraseBank.loadDefault(), config: config)
    }

    /// Run the full local analysis. `referenceAudio`/`userAudio` are optional; when both are present
    /// they drive time alignment, otherwise frames are compared by index.
    public func analyze(
        reference rawReference: PoseSequence,
        user rawUser: PoseSequence,
        referenceAudio: AudioSignal? = nil,
        userAudio: AudioSignal? = nil,
        limit: Int = 5
    ) -> AnalysisResult {

        // 1. Normalize both takes (kill height/zoom/position differences).
        let reference = PoseNormalizer.normalize(rawReference)
        var user = PoseNormalizer.normalize(rawUser)

        // 2. Mirror-align the user to the reference.
        user = MirrorAligner.align(reference: reference, user: user)

        // 3. Audio alignment (if we have both tracks).
        var alignment: FrameAlignment?
        if let refAudio = referenceAudio, let usrAudio = userAudio {
            alignment = AudioAligner.align(reference: refAudio, user: usrAudio)
        }

        // 4. Diff → problems.
        let allProblems = DiffEngine.analyze(reference: reference, user: user, alignment: alignment, config: config)

        // 5. Select Top-N.
        let top = ProblemSelector.topProblems(allProblems, limit: limit)

        // 6. Annotate each with a phrase from the local bank.
        var generator = SystemRandomNumberGenerator()
        var annotated: [ProblemPoint] = []
        var matches: [PhraseMatch] = []
        for var problem in top {
            let m = phraseBank.match(problem)
            matches.append(m)
            problem.phraseKey = m.matchedKey
            problem.needsLLM = m.needsLLM
            problem.phrase = m.phrases.randomElement(using: &generator)
            annotated.append(problem)
        }

        // 7. Flag which single problem (if any) is worth escalating to the LLM fallback.
        let escalateIndex = LLMFallbackPolicy.problemToEscalate(top: annotated, matches: matches)

        return AnalysisResult(problems: annotated, matches: matches, escalateIndex: escalateIndex, alignment: alignment)
    }

    /// Build the structured LLM request for a chosen problem (numeric summary only — no video).
    public func buildLLMRequest(for problem: ProblemPoint, section: LLMRequest.Section? = nil) -> LLMRequest {
        let issue = LLMRequest.Issue(
            errorClass: problem.errorClass,
            bodyPart: problem.bodyPart,
            direction: problem.direction,
            severity: problem.severity,
            detail: "metricDelta=\(String(format: "%.3f", problem.metricDelta)), key=\(problem.key)",
            localCandidate: problem.phrase
        )
        return LLMRequest(topIssues: [issue], section: section)
    }
}

/// The full output of one comparison.
public struct AnalysisResult: Sendable {
    /// The annotated Top-N problems (each with its coaching phrase, if resolved locally).
    public var problems: [ProblemPoint]
    /// The phrase-bank match detail for each problem (parallel to `problems`).
    public var matches: [PhraseMatch]
    /// Index into `problems` of the one problem worth escalating to the LLM, if any.
    public var escalateIndex: Int?
    /// The audio alignment used, if any.
    public var alignment: FrameAlignment?

    public init(problems: [ProblemPoint], matches: [PhraseMatch], escalateIndex: Int?, alignment: FrameAlignment?) {
        self.problems = problems
        self.matches = matches
        self.escalateIndex = escalateIndex
        self.alignment = alignment
    }
}
