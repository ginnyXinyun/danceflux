import XCTest
@testable import DancefluxCore

/// Verifies the diff engine classifies measured differences into the right
/// (error_class, direction, severity), both at the pure `classify` level and end-to-end from
/// synthetic pose sequences.
final class DiffEngineTests: XCTestCase {

    private let config = DiffConfig.default

    private func measurement(
        _ part: BodyPart = .arm,
        present: (ref: Bool, usr: Bool) = (true, true),
        reachRatio: Double? = nil,
        angle: Double? = nil,
        normalizedDistance: Double = 0,
        vSign: Double = 0,
        hSign: Double = 0
    ) -> BodyPartMeasurement {
        BodyPartMeasurement(bodyPart: part, startTime: 0, endTime: 1,
                            presentInReference: present.ref, presentInUser: present.usr,
                            normalizedDistance: normalizedDistance, reachRatio: reachRatio,
                            angleErrorDegrees: angle, verticalSign: vSign, horizontalSign: hSign)
    }

    // MARK: - classify (pure core)

    func testAmplitudeUnderModerate() throws {
        let p = try XCTUnwrap(DiffEngine.classify(measurement(reachRatio: 0.6), config: config))
        XCTAssertEqual(p.errorClass, .amplitude)
        XCTAssertEqual(p.direction, .under)
        XCTAssertEqual(p.severity, .moderate)
        XCTAssertEqual(p.metricDelta, 0.4, accuracy: 1e-9)
    }

    func testAmplitudeUnderMinorAndMajor() throws {
        let minor = try XCTUnwrap(DiffEngine.classify(measurement(reachRatio: 0.9), config: config))
        XCTAssertEqual(minor.severity, .minor)

        let major = try XCTUnwrap(DiffEngine.classify(measurement(reachRatio: 0.3), config: config))
        XCTAssertEqual(major.severity, .major)
        XCTAssertEqual(major.direction, .under)
    }

    func testAmplitudeOver() throws {
        let p = try XCTUnwrap(DiffEngine.classify(measurement(reachRatio: 1.4), config: config))
        XCTAssertEqual(p.errorClass, .amplitude)
        XCTAssertEqual(p.direction, .over)
        XCTAssertEqual(p.severity, .moderate) // over by 0.4 → moderate
    }

    func testAngleMajor() throws {
        let p = try XCTUnwrap(DiffEngine.classify(measurement(.torso, angle: 40, vSign: 1), config: config))
        XCTAssertEqual(p.errorClass, .angleOrientation)
        XCTAssertEqual(p.severity, .major) // 40° > 25°
        XCTAssertEqual(p.direction, .tooHigh)
        XCTAssertEqual(p.metricDelta, 40, accuracy: 1e-9)
    }

    func testAngleMinorDirectionFromHorizontalSign() throws {
        let p = try XCTUnwrap(DiffEngine.classify(measurement(.torso, angle: 8, hSign: -1), config: config))
        XCTAssertEqual(p.severity, .minor) // ≤ 12°
        XCTAssertEqual(p.direction, .tooIn)
    }

    func testMissingAndExtra() throws {
        let missing = try XCTUnwrap(DiffEngine.classify(measurement(.leg, present: (true, false)), config: config))
        XCTAssertEqual(missing.errorClass, .missingExtra)
        XCTAssertEqual(missing.direction, .missed)
        XCTAssertEqual(missing.severity, .major)

        let extra = try XCTUnwrap(DiffEngine.classify(measurement(.arm, present: (false, true)), config: config))
        XCTAssertEqual(extra.direction, .extra)
        XCTAssertEqual(extra.severity, .major)
    }

    func testWithinToleranceReturnsNil() {
        XCTAssertNil(DiffEngine.classify(measurement(reachRatio: 0.99, normalizedDistance: 0), config: config))
    }

    // MARK: - Full sequence analysis

    /// Reference and user identical except the user's arms only reach 60% as far → the engine
    /// should surface exactly one problem: amplitude / arm / under / moderate.
    func testAnalyzeSyntheticSequenceDetectsShortArm() throws {
        func frame(wristY: Double) -> PoseFrame {
            PoseFrame(timestamp: 0, joints: [
                .leftShoulder: PosePoint(x: 0.4, y: 0.8),
                .rightShoulder: PosePoint(x: 0.6, y: 0.8),
                .leftHip: PosePoint(x: 0.45, y: 0.5),
                .rightHip: PosePoint(x: 0.55, y: 0.5),
                .leftWrist: PosePoint(x: 0.4, y: wristY),
                .rightWrist: PosePoint(x: 0.6, y: wristY),
                .leftAnkle: PosePoint(x: 0.45, y: 0.1),
                .rightAnkle: PosePoint(x: 0.55, y: 0.1),
            ])
        }
        // reference arm reach = 0.8 − 0.2 = 0.6; user arm reach = 0.8 − 0.44 = 0.36 → ratio 0.6.
        let reference = PoseNormalizer.normalize(PoseSequence(frames: [frame(wristY: 0.2), frame(wristY: 0.2)], fps: 30))
        let user = PoseNormalizer.normalize(PoseSequence(frames: [frame(wristY: 0.44), frame(wristY: 0.44)], fps: 30))

        let problems = DiffEngine.analyze(reference: reference, user: user, config: config)

        let arm = try XCTUnwrap(problems.first { $0.bodyPart == .arm })
        XCTAssertEqual(arm.errorClass, .amplitude)
        XCTAssertEqual(arm.direction, .under)
        XCTAssertEqual(arm.severity, .moderate)
        // Legs match → no leg problem.
        XCTAssertFalse(problems.contains { $0.bodyPart == .leg })
    }

    // MARK: - Problem selection

    func testTopProblemsRanksBySeverityThenDelta() {
        let minor = ProblemPoint(errorClass: .rhythm, bodyPart: .whole, direction: .lag, severity: .minor, startTime: 0, endTime: 1, metricDelta: 0.9)
        let majorSmall = ProblemPoint(errorClass: .amplitude, bodyPart: .arm, direction: .under, severity: .major, startTime: 0, endTime: 1, metricDelta: 0.2)
        let majorBig = ProblemPoint(errorClass: .angleOrientation, bodyPart: .torso, direction: .tooIn, severity: .major, startTime: 0, endTime: 1, metricDelta: 0.8)

        let top = ProblemSelector.topProblems([minor, majorSmall, majorBig], limit: 2)
        XCTAssertEqual(top.count, 2)
        XCTAssertEqual(top[0].severity, .major)
        XCTAssertEqual(top[0].metricDelta, 0.8, accuracy: 1e-9) // bigger-delta major first
        XCTAssertEqual(top[1].metricDelta, 0.2, accuracy: 1e-9)
    }

    // MARK: - Audio alignment (bonus)

    func testAudioAlignmentRecoversKnownShift() {
        let rate = 1000.0
        func bump(center: Int, length: Int) -> [Float] {
            (0..<length).map { i in
                let d = Double(i - center)
                return Float(exp(-(d * d) / (2 * 40 * 40)))
            }
        }
        let reference = AudioSignal(samples: bump(center: 300, length: 1000), sampleRate: rate)
        let user = AudioSignal(samples: bump(center: 400, length: 1000), sampleRate: rate) // +100 samples = 0.1s

        let alignment = AudioAligner.align(reference: reference, user: user, windowMs: 20, maxLagSeconds: 1)
        XCTAssertEqual(abs(alignment.offsetSeconds), 0.1, accuracy: 0.03)
        XCTAssertGreaterThan(alignment.score, 0.5)
    }

    // MARK: - End-to-end pipeline (annotation)

    func testPipelineAnnotatesProblemsWithPhrases() throws {
        func frame(wristY: Double) -> PoseFrame {
            PoseFrame(timestamp: 0, joints: [
                .leftShoulder: PosePoint(x: 0.4, y: 0.8),
                .rightShoulder: PosePoint(x: 0.6, y: 0.8),
                .leftHip: PosePoint(x: 0.45, y: 0.5),
                .rightHip: PosePoint(x: 0.55, y: 0.5),
                .leftWrist: PosePoint(x: 0.4, y: wristY),
                .rightWrist: PosePoint(x: 0.6, y: wristY),
                .leftAnkle: PosePoint(x: 0.45, y: 0.1),
                .rightAnkle: PosePoint(x: 0.55, y: 0.1),
            ])
        }
        let reference = PoseSequence(frames: [frame(wristY: 0.2)], fps: 30)
        let user = PoseSequence(frames: [frame(wristY: 0.44)], fps: 30)

        let pipeline = try DancefluxPipeline.withDefaultPhraseBank()
        let result = pipeline.analyze(reference: reference, user: user)

        XCTAssertFalse(result.problems.isEmpty)
        let arm = try XCTUnwrap(result.problems.first { $0.bodyPart == .arm })
        XCTAssertEqual(arm.phraseKey, "amplitude|arm|under|moderate")
        XCTAssertNotNil(arm.phrase)
        XCTAssertFalse(arm.phrase!.isEmpty)
    }
}
