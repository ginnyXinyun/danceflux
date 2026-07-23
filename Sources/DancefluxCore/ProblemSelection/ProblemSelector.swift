import Foundation

/// Picks the "Top N most worth fixing" problems from everything the diff engine found.
///
/// Ranking (schema §2.1): severity first (major > moderate > minor), then the quantitative delta,
/// then error-class priority as the same-score tie-break (missing_extra beats rhythm, etc.).
public enum ProblemSelector {

    public static func topProblems(_ problems: [ProblemPoint], limit: Int = 5) -> [ProblemPoint] {
        let sorted = problems.sorted { a, b in
            if a.severity.rank != b.severity.rank { return a.severity.rank > b.severity.rank }
            if a.metricDelta != b.metricDelta { return a.metricDelta > b.metricDelta }
            return a.errorClass.priority < b.errorClass.priority
        }
        return Array(sorted.prefix(limit))
    }
}
