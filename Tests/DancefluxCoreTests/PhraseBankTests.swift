import XCTest
@testable import DancefluxCore

/// Verifies the lookup ladder from docs/phrase-bank/schema.md §4:
/// exact → nearest-severity → direction-generalized → part-generalized → LLM.
final class PhraseBankTests: XCTestCase {

    private var bank: PhraseBank!

    override func setUpWithError() throws {
        bank = try PhraseBank.loadDefault()
    }

    private func problem(_ ec: ErrorClass, _ bp: BodyPart, _ dir: Direction, _ sev: Severity) -> ProblemPoint {
        ProblemPoint(errorClass: ec, bodyPart: bp, direction: dir, severity: sev,
                     startTime: 0, endTime: 1, metricDelta: 0.5)
    }

    // 1. Exact hit.
    func testExactHit() {
        let m = bank.match(problem(.amplitude, .arm, .under, .moderate))
        XCTAssertEqual(m.tier, .exact)
        XCTAssertEqual(m.matchedKey, "amplitude|arm|under|moderate")
        XCTAssertFalse(m.phrases.isEmpty)
        XCTAssertFalse(m.needsLLM)
    }

    // 2. Severity degrade: missing_extra|arm|missed has {major, moderate} but not minor;
    //    a `minor` query should degrade to the nearest available severity (moderate).
    func testSeverityDegrade() {
        let m = bank.match(problem(.missingExtra, .arm, .missed, .minor))
        XCTAssertEqual(m.tier, .severityDegraded)
        XCTAssertEqual(m.matchedKey, "missing_extra|arm|missed|moderate")
        XCTAssertFalse(m.phrases.isEmpty)
    }

    // 3. Direction generalization: amplitude|shoulder|under has no entry, but the direction-preserving
    //    fallback amplitude|*|under|* catches it.
    func testDirectionGeneralization() {
        let m = bank.match(problem(.amplitude, .shoulder, .under, .moderate))
        XCTAssertEqual(m.tier, .directionGeneralized)
        XCTAssertEqual(m.matchedKey, "amplitude|*|under|*")
        XCTAssertFalse(m.phrases.isEmpty)
    }

    // 4. Part generalization: an angle_orientation combo with no precise entry and no direction-level
    //    fallback lands on the coarsest class-level fallback angle_orientation|*|*|*.
    func testPartGeneralization() {
        let m = bank.match(problem(.angleOrientation, .ankleFoot, .overTurned, .minor))
        XCTAssertEqual(m.tier, .partGeneralized)
        XCTAssertEqual(m.matchedKey, "angle_orientation|*|*|*")
        XCTAssertFalse(m.phrases.isEmpty)
    }

    // 5a. Guaranteed non-empty: any angle_orientation problem always resolves locally (never empty),
    //     because angle_orientation has a universal fallback.
    func testFallbackNeverEmptyForCoveredClass() {
        for part in BodyPart.allCases {
            for dir in Direction.allCases {
                let m = bank.match(problem(.angleOrientation, part, dir, .moderate))
                XCTAssertFalse(m.phrases.isEmpty, "angle_orientation|\(part.rawValue)|\(dir.rawValue) came back empty")
                XCTAssertFalse(m.needsLLM)
            }
        }
    }

    // 5b. The ladder can legitimately end at the LLM: amplitude|shoulder|too_high has no entry and
    //     amplitude only has under/over fallbacks (no universal), so it escalates.
    func testEscalatesToLLMWhenNoLocalCoverage() {
        let m = bank.match(problem(.amplitude, .shoulder, .tooHigh, .minor))
        XCTAssertEqual(m.tier, .none)
        XCTAssertTrue(m.needsLLM)
        XCTAssertTrue(m.phrases.isEmpty)
        XCTAssertNil(m.matchedKey)
    }

    // Random selection is deterministic under a seeded RNG and always returns a candidate phrase.
    func testPhraseSelectionIsSeededAndInBounds() {
        let p = problem(.amplitude, .arm, .under, .moderate)
        let candidates = Set(bank.match(p).phrases)

        var rngA = SeededGenerator(seed: 42)
        var rngB = SeededGenerator(seed: 42)
        let a = bank.phrase(for: p, using: &rngA)
        let b = bank.phrase(for: p, using: &rngB)
        XCTAssertNotNil(a)
        XCTAssertEqual(a?.phrase, b?.phrase, "same seed must pick the same phrase")
        XCTAssertTrue(candidates.contains(a!.phrase))
    }

    // The bundled resource actually decoded.
    func testMetadataLoaded() {
        XCTAssertEqual(bank.meta.lang, "zh-CN")
        XCTAssertFalse(bank.meta.version.isEmpty)
    }
}
