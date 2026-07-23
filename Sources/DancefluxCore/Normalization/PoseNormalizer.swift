import Foundation

/// Torso-anchored normalization: removes camera position and subject-height differences so two
/// dancers filmed at different distances/framings become directly comparable.
///
/// Strategy (schema notes / "以躯干为基准"):
///  - origin  = hip center (root, or midpoint of left/right hip)
///  - scale   = torso length = |shoulderCenter − hipCenter|
///  - every joint p ↦ (p − origin) / scale
///
/// After this, the hip center sits at (0, 0) and the shoulder center is one unit away — so scale
/// (height/zoom) and translation (where in frame) are both factored out. All functions are pure.
public enum PoseNormalizer {

    /// The anchor (origin + scale) for a frame, or nil if the torso landmarks are missing/degenerate.
    public static func anchor(for frame: PoseFrame) -> (origin: PosePoint, scale: Double)? {
        guard let hip = hipCenter(frame), let shoulder = shoulderCenter(frame) else { return nil }
        let scale = Geometry.distance(shoulder, hip)
        guard scale > 1e-9 else { return nil }
        return (hip, scale)
    }

    /// Normalize one frame. Returns nil when the torso can't be located (caller decides how to handle).
    public static func normalize(_ frame: PoseFrame) -> PoseFrame? {
        guard let (origin, scale) = anchor(for: frame) else { return nil }
        var out: [JointName: PosePoint] = [:]
        out.reserveCapacity(frame.joints.count)
        for (name, p) in frame.joints {
            out[name] = PosePoint(
                x: (p.x - origin.x) / scale,
                y: (p.y - origin.y) / scale,
                confidence: p.confidence
            )
        }
        return PoseFrame(timestamp: frame.timestamp, joints: out)
    }

    /// Normalize a whole sequence. Frames whose torso can't be located are passed through unchanged
    /// (so timing/indexing is preserved for downstream alignment).
    public static func normalize(_ sequence: PoseSequence) -> PoseSequence {
        let frames = sequence.frames.map { normalize($0) ?? $0 }
        return PoseSequence(frames: frames, fps: sequence.fps)
    }

    // MARK: - Torso landmarks

    /// Hip center: prefer Vision's `root`, else midpoint of the two hips.
    static func hipCenter(_ frame: PoseFrame) -> PosePoint? {
        if let root = frame.point(.root) { return root }
        if let l = frame.point(.leftHip), let r = frame.point(.rightHip) {
            return Geometry.midpoint(l, r)
        }
        return nil
    }

    /// Shoulder center: prefer `neck`, else midpoint of the two shoulders.
    static func shoulderCenter(_ frame: PoseFrame) -> PosePoint? {
        if let l = frame.point(.leftShoulder), let r = frame.point(.rightShoulder) {
            return Geometry.midpoint(l, r)
        }
        if let neck = frame.point(.neck) { return neck }
        return nil
    }
}
