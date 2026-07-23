import Foundation

/// Detects and corrects left/right mirroring. A user often films themselves facing the camera
/// while the reference faces the other way (or vice versa); comparing joint-by-joint without
/// un-mirroring would flag the whole body as "wrong". This module folds that out.
///
/// Works on torso-normalized frames (hip center at origin), where a mirror is simply x ↦ −x plus
/// swapping the left/right joint labels.
public enum MirrorAligner {

    /// Mirror a single normalized frame about the vertical axis (x = 0) and swap L/R joint labels.
    public static func mirror(_ frame: PoseFrame) -> PoseFrame {
        var out: [JointName: PosePoint] = [:]
        out.reserveCapacity(frame.joints.count)
        for (name, p) in frame.joints {
            out[name.mirrored] = PosePoint(x: -p.x, y: p.y, confidence: p.confidence)
        }
        return PoseFrame(timestamp: frame.timestamp, joints: out)
    }

    /// Mean per-joint distance between two frames over the joints they share.
    static func meanJointDistance(_ a: PoseFrame, _ b: PoseFrame) -> Double? {
        var total = 0.0
        var n = 0
        for (name, pa) in a.joints {
            guard let pb = b.joints[name] else { continue }
            total += Geometry.distance(pa, pb)
            n += 1
        }
        return n > 0 ? total / Double(n) : nil
    }

    /// Decide whether `user` is mirrored relative to `reference` by comparing the average as-is
    /// cost against the average mirrored cost across overlapping frames. Inputs should be normalized.
    public static func isMirrored(reference: PoseSequence, user: PoseSequence) -> Bool {
        let n = min(reference.count, user.count)
        guard n > 0 else { return false }
        var asIs = 0.0
        var mirrored = 0.0
        var samples = 0
        for i in 0..<n {
            let ref = reference[i]
            let usr = user[i]
            if let d = meanJointDistance(ref, usr) { asIs += d; samples += 1 }
            if let dm = meanJointDistance(ref, mirror(usr)) { mirrored += dm }
        }
        guard samples > 0 else { return false }
        return mirrored < asIs
    }

    /// Return `user` mirrored if that better matches `reference`, else `user` unchanged.
    public static func align(reference: PoseSequence, user: PoseSequence) -> PoseSequence {
        guard isMirrored(reference: reference, user: user) else { return user }
        return PoseSequence(frames: user.frames.map(mirror), fps: user.fps)
    }
}
