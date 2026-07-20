import Foundation

/// Decoded representation of `phrase-bank.json` (see docs/phrase-bank/schema.md).
/// Uses `.convertFromSnakeCase`, so JSON `error_class` → `errorClass`, `body_part` → `bodyPart`, etc.
public struct PhraseBankData: Decodable, Sendable {
    public let meta: Meta
    public let entries: [Entry]
    public let fallbacks: [Fallback]

    public struct Meta: Decodable, Sendable {
        public let version: String
        public let lang: String
        public let product: String?
        public let description: String?
    }

    /// A precise entry — key = error_class|body_part|direction|severity, all concrete.
    public struct Entry: Decodable, Sendable {
        public let key: String
        public let errorClass: ErrorClass
        public let bodyPart: BodyPart
        public let direction: Direction
        public let severity: Severity
        public let label: String
        public let phrases: [String]
    }

    /// A fallback — key may contain `*` wildcards (e.g. `amplitude|*|under|*`, `rhythm|*|*|*`).
    public struct Fallback: Decodable, Sendable {
        public let key: String
        public let label: String
        public let phrases: [String]
    }
}
