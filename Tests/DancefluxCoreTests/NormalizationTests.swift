import XCTest
@testable import DancefluxCore

/// Verifies torso-anchored normalization is invariant to scale (height/zoom) and translation
/// (position in frame) — the whole point of the module.
final class NormalizationTests: XCTestCase {

    /// A frame with a full torso plus arms/legs.
    private func sampleFrame() -> PoseFrame {
        PoseFrame(timestamp: 0, joints: [
            .leftShoulder: PosePoint(x: 0.4, y: 0.8),
            .rightShoulder: PosePoint(x: 0.6, y: 0.8),
            .leftHip: PosePoint(x: 0.45, y: 0.5),
            .rightHip: PosePoint(x: 0.55, y: 0.5),
            .leftWrist: PosePoint(x: 0.3, y: 0.9),
            .rightAnkle: PosePoint(x: 0.58, y: 0.1),
        ])
    }

    /// Apply an affine transform p ↦ (k·x + tx, k·y + ty) to every joint.
    private func transform(_ frame: PoseFrame, scale k: Double, tx: Double, ty: Double) -> PoseFrame {
        var joints: [JointName: PosePoint] = [:]
        for (name, p) in frame.joints {
            joints[name] = PosePoint(x: k * p.x + tx, y: k * p.y + ty, confidence: p.confidence)
        }
        return PoseFrame(timestamp: frame.timestamp, joints: joints)
    }

    func testNormalizationIsScaleAndTranslationInvariant() throws {
        let original = sampleFrame()
        let moved = transform(original, scale: 2.5, tx: 5.0, ty: -3.0)

        let normOriginal = try XCTUnwrap(PoseNormalizer.normalize(original))
        let normMoved = try XCTUnwrap(PoseNormalizer.normalize(moved))

        for name in original.joints.keys {
            let a = try XCTUnwrap(normOriginal.point(name))
            let b = try XCTUnwrap(normMoved.point(name))
            XCTAssertEqual(a.x, b.x, accuracy: 1e-9, "\(name).x not invariant")
            XCTAssertEqual(a.y, b.y, accuracy: 1e-9, "\(name).y not invariant")
        }
    }

    func testNormalizationPlacesHipAtOriginAndUnitTorso() throws {
        let normalized = try XCTUnwrap(PoseNormalizer.normalize(sampleFrame()))
        let hip = try XCTUnwrap(PoseNormalizer.hipCenter(normalized))
        let shoulder = try XCTUnwrap(PoseNormalizer.shoulderCenter(normalized))

        // Hip center at origin.
        XCTAssertEqual(hip.x, 0, accuracy: 1e-9)
        XCTAssertEqual(hip.y, 0, accuracy: 1e-9)
        // Torso length normalized to 1.
        XCTAssertEqual(Geometry.distance(shoulder, hip), 1.0, accuracy: 1e-9)
    }

    func testKnownNormalizedValue() throws {
        // hipCenter=(0.5,0.5), shoulderCenter=(0.5,0.8), torsoLen=0.3.
        // leftWrist=(0.3,0.9) → ((0.3-0.5)/0.3, (0.9-0.5)/0.3) = (-0.6667, 1.3333).
        let normalized = try XCTUnwrap(PoseNormalizer.normalize(sampleFrame()))
        let wrist = try XCTUnwrap(normalized.point(.leftWrist))
        XCTAssertEqual(wrist.x, -0.2 / 0.3, accuracy: 1e-9)
        XCTAssertEqual(wrist.y, 0.4 / 0.3, accuracy: 1e-9)
    }

    func testMissingTorsoReturnsNil() {
        let frame = PoseFrame(timestamp: 0, joints: [.nose: PosePoint(x: 0.5, y: 0.9)])
        XCTAssertNil(PoseNormalizer.normalize(frame))
    }
}
