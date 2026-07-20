import Foundation

public enum PhraseBankError: Error, Sendable {
    case resourceMissing
    case decodeFailed(String)
}

/// The result of looking a problem up in the phrase bank.
public struct PhraseMatch: Equatable, Sendable {
    /// Which rung of the lookup ladder produced this match (schema §4).
    public enum Tier: String, Sendable {
        case exact                 // 1. class|part|direction|severity  (entries)
        case severityDegraded      // 2. nearest severity, same class|part|direction  (entries)
        case directionGeneralized  // 3. fallback that keeps the direction: class|part|direction|* or class|*|direction|*
        case partGeneralized       // 4. fallback that also drops the direction: class|*|*|*
        case none                  // 5. nothing local → LLM fallback
    }

    public let tier: Tier
    /// The concrete/wildcard key that matched, or nil for `.none`.
    public let matchedKey: String?
    /// Candidate phrases (2–3, semantically equivalent). Empty only when `.none`.
    public let phrases: [String]

    /// True when the local bank had nothing and the LLM fallback layer should be consulted.
    public var needsLLM: Bool { tier == .none }

    public static let none = PhraseMatch(tier: .none, matchedKey: nil, phrases: [])
}

/// The local phrase bank: exact lookup with graceful degradation, zero network, zero latency.
///
/// Lookup ladder (docs/phrase-bank/schema.md §4):
///   1. exact key                → entries
///   2. nearest severity         → entries
///   3. direction generalization → fallbacks  class|part|direction|*
///   4. part generalization      → fallbacks  class|*|direction|*  then  class|*|*|*
///   5. nothing → hand to the LLM fallback layer
public final class PhraseBank: Sendable {

    public let meta: PhraseBankData.Meta
    private let entriesByKey: [String: [String]]
    private let fallbacksByKey: [String: [String]]

    // MARK: - Construction

    public init(data: PhraseBankData) {
        self.meta = data.meta
        var entries: [String: [String]] = [:]
        for e in data.entries { entries[e.key] = e.phrases }
        self.entriesByKey = entries

        var fallbacks: [String: [String]] = [:]
        for f in data.fallbacks { fallbacks[f.key] = f.phrases }
        self.fallbacksByKey = fallbacks
    }

    /// Load and decode raw JSON data.
    public static func load(from jsonData: Data) throws -> PhraseBank {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            let data = try decoder.decode(PhraseBankData.self, from: jsonData)
            return PhraseBank(data: data)
        } catch {
            throw PhraseBankError.decodeFailed(String(describing: error))
        }
    }

    /// Load the bundled `phrase-bank.json` resource.
    public static func loadDefault() throws -> PhraseBank {
        let candidates: [URL?] = [
            Bundle.module.url(forResource: "phrase-bank", withExtension: "json"),
            Bundle.module.url(forResource: "phrase-bank", withExtension: "json", subdirectory: "Resources"),
        ]
        guard let url = candidates.compactMap({ $0 }).first else {
            throw PhraseBankError.resourceMissing
        }
        let data = try Data(contentsOf: url)
        return try load(from: data)
    }

    // MARK: - Lookup

    /// Look up the candidate phrases for a problem, following the degradation ladder.
    public func match(_ problem: ProblemPoint) -> PhraseMatch {
        match(
            errorClass: problem.errorClass,
            bodyPart: problem.bodyPart,
            direction: problem.direction,
            severity: problem.severity
        )
    }

    /// Look up by explicit dimensions (handy for tests / tools).
    public func match(errorClass ec: ErrorClass, bodyPart bp: BodyPart, direction dir: Direction, severity sev: Severity) -> PhraseMatch {
        let c = ec.rawValue
        let p = bp.rawValue
        let d = dir.rawValue

        // 1. Exact.
        let exactKey = "\(c)|\(p)|\(d)|\(sev.rawValue)"
        if let phrases = entriesByKey[exactKey] {
            return PhraseMatch(tier: .exact, matchedKey: exactKey, phrases: phrases)
        }

        // 2. Nearest-severity degrade (still in entries).
        for s in Self.nearestSeverities(from: sev) {
            let k = "\(c)|\(p)|\(d)|\(s.rawValue)"
            if let phrases = entriesByKey[k] {
                return PhraseMatch(tier: .severityDegraded, matchedKey: k, phrases: phrases)
            }
        }

        // 3. Direction generalization — fallbacks that still respect the direction.
        //    Probe order per schema §4: class|part|direction|*  then  class|*|direction|*.
        let dirKeyPart = "\(c)|\(p)|\(d)|*"
        if let phrases = fallbacksByKey[dirKeyPart] {
            return PhraseMatch(tier: .directionGeneralized, matchedKey: dirKeyPart, phrases: phrases)
        }
        let dirKeyWild = "\(c)|*|\(d)|*"
        if let phrases = fallbacksByKey[dirKeyWild] {
            return PhraseMatch(tier: .directionGeneralized, matchedKey: dirKeyWild, phrases: phrases)
        }

        // 4. Part generalization — the coarsest class-level fallback (direction dropped): class|*|*|*.
        let classKeyWild = "\(c)|*|*|*"
        if let phrases = fallbacksByKey[classKeyWild] {
            return PhraseMatch(tier: .partGeneralized, matchedKey: classKeyWild, phrases: phrases)
        }

        // 5. Nothing local → LLM.
        return .none
    }

    /// Convenience: pick one phrase (uniform random) for a problem, or nil if it needs the LLM.
    public func phrase<G: RandomNumberGenerator>(for problem: ProblemPoint, using generator: inout G) -> (phrase: String, key: String)? {
        let m = match(problem)
        guard let key = m.matchedKey, let picked = m.phrases.randomElement(using: &generator) else { return nil }
        return (picked, key)
    }

    /// Same as above with the system RNG.
    public func phrase(for problem: ProblemPoint) -> (phrase: String, key: String)? {
        var g = SystemRandomNumberGenerator()
        return phrase(for: problem, using: &g)
    }

    // MARK: - Severity degradation order

    /// Severities to try (nearest first) when the exact severity misses. Tie (from `moderate`,
    /// where minor and major are equidistant) prefers the higher severity — safer to over-warn.
    static func nearestSeverities(from severity: Severity) -> [Severity] {
        switch severity {
        case .minor: return [.moderate, .major]
        case .moderate: return [.major, .minor]
        case .major: return [.moderate, .minor]
        }
    }
}
