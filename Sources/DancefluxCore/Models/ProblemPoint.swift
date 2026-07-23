import Foundation

/// One thing the user should fix: a time interval, a classified difference, the quantified delta
/// that triggered it, and (once resolved) the coaching phrase pulled from the phrase bank.
public struct ProblemPoint: Codable, Equatable, Sendable {
    // Classification (the 4 dimensions the phrase bank is keyed on).
    public var errorClass: ErrorClass
    public var bodyPart: BodyPart
    public var direction: Direction
    public var severity: Severity

    // Where in the routine this happens (seconds).
    public var startTime: Double
    public var endTime: Double

    /// The normalized quantitative difference that triggered this problem (torso-normalized units,
    /// or degrees for angle classes). Higher = worse. Used for Top-5 ranking.
    public var metricDelta: Double

    // Filled in by PhraseBank after classification.
    /// The coaching phrase shown to the user (nil until resolved).
    public var phrase: String?
    /// The phrase-bank key/tier that produced `phrase` (for debugging / analytics).
    public var phraseKey: String?
    /// Whether this problem was flagged for the LLM fallback layer instead of the local bank.
    public var needsLLM: Bool

    public init(
        errorClass: ErrorClass,
        bodyPart: BodyPart,
        direction: Direction,
        severity: Severity,
        startTime: Double,
        endTime: Double,
        metricDelta: Double,
        phrase: String? = nil,
        phraseKey: String? = nil,
        needsLLM: Bool = false
    ) {
        self.errorClass = errorClass
        self.bodyPart = bodyPart
        self.direction = direction
        self.severity = severity
        self.startTime = startTime
        self.endTime = endTime
        self.metricDelta = metricDelta
        self.phrase = phrase
        self.phraseKey = phraseKey
        self.needsLLM = needsLLM
    }

    /// The exact phrase-bank key: `error_class|body_part|direction|severity`.
    public var key: String {
        "\(errorClass.rawValue)|\(bodyPart.rawValue)|\(direction.rawValue)|\(severity.rawValue)"
    }
}
