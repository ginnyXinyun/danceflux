import SwiftUI
import DancefluxCore

// MARK: - Skeleton drawing helpers
//
// The poses themselves are real DancefluxCore `PoseFrame`s (`[JointName: PosePoint]`), using Vision's
// convention: normalized 0…1, origin bottom-left, y up. `Skeleton` only adds the bone topology and
// the coordinate flip needed to paint them into a SwiftUI `Canvas` (origin top-left, y down).

enum Skeleton {

    /// The bones we connect. Pure UI concern — DancefluxCore doesn't prescribe a drawing topology.
    static let bones: [(JointName, JointName)] = [
        (.nose, .neck),
        (.neck, .leftShoulder), (.neck, .rightShoulder),
        (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.neck, .root),
        (.root, .leftHip), (.root, .rightHip),
        (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]

    /// Map a normalized (y-up) pose point into a drawing rect (y-down).
    static func project(_ p: PosePoint, in rect: CGRect) -> CGPoint {
        CGPoint(
            x: rect.minX + CGFloat(p.x) * rect.width,
            y: rect.minY + CGFloat(1 - p.y) * rect.height
        )
    }
}

// MARK: - Sample poses
//
// Hand-authored joint layouts so every screen renders "full of data" in Xcode Previews without a
// real video. A neutral standing figure plus per-problem variants (你 vs 标准 differ only where the
// coaching note points).

enum SamplePose {

    private static func p(_ x: Double, _ y: Double, _ c: Double = 0.95) -> PosePoint {
        PosePoint(x: x, y: y, confidence: c)
    }

    /// Neutral, roughly-centered standing figure. Vision coords (y up).
    static func base() -> [JointName: PosePoint] {
        [
            .nose:          p(0.50, 0.93),
            .neck:          p(0.50, 0.83),
            .leftShoulder:  p(0.41, 0.81),
            .rightShoulder: p(0.59, 0.81),
            .leftElbow:     p(0.35, 0.69),
            .rightElbow:    p(0.65, 0.69),
            .leftWrist:     p(0.31, 0.57),
            .rightWrist:    p(0.69, 0.57),
            .root:          p(0.50, 0.58),
            .leftHip:       p(0.44, 0.57),
            .rightHip:      p(0.56, 0.57),
            .leftKnee:      p(0.44, 0.37),
            .rightKnee:     p(0.56, 0.37),
            .leftAnkle:     p(0.43, 0.15),
            .rightAnkle:    p(0.57, 0.15),
        ]
    }

    static func frame(_ joints: [JointName: PosePoint]) -> PoseFrame {
        PoseFrame(timestamp: 0, joints: joints)
    }

    /// Apply a set of joint overrides on top of the base pose.
    private static func variant(_ overrides: [JointName: PosePoint]) -> PoseFrame {
        var j = base()
        for (k, v) in overrides { j[k] = v }
        return frame(j)
    }

    // Each entry returns (you, standard) for one problem.

    /// 1 · 左手臂没抬到位 — your left arm hangs low, the reference has it raised high.
    static var armUnderReach: (you: PoseFrame, std: PoseFrame) {
        let you = variant([
            .leftElbow: p(0.34, 0.66),
            .leftWrist: p(0.30, 0.55),
        ])
        let std = variant([
            .leftElbow: p(0.36, 0.90),
            .leftWrist: p(0.31, 1.02),
        ])
        return (you, std)
    }

    /// 2 · 这拍少了个转身 — reference twists the whole torso open; you stay square.
    static var missingTurn: (you: PoseFrame, std: PoseFrame) {
        let you = base_frame
        let std = variant([
            .leftShoulder:  p(0.47, 0.82),
            .rightShoulder: p(0.63, 0.79),
            .leftElbow:     p(0.42, 0.70),
            .rightElbow:    p(0.70, 0.72),
            .leftWrist:     p(0.40, 0.60),
            .rightWrist:    p(0.74, 0.63),
            .leftHip:       p(0.47, 0.57),
            .rightHip:      p(0.60, 0.56),
            .nose:          p(0.55, 0.93),
        ])
        return (you, std)
    }

    /// 3 · 该用腰带,你用手甩了 — reference drives from the waist (hips shifted); you only fling the arm.
    static var waistLead: (you: PoseFrame, std: PoseFrame) {
        let you = variant([
            .rightElbow: p(0.70, 0.72),
            .rightWrist: p(0.80, 0.74),
        ])
        let std = variant([
            .root:       p(0.55, 0.58),
            .leftHip:    p(0.49, 0.57),
            .rightHip:   p(0.61, 0.56),
            .rightElbow: p(0.66, 0.70),
            .rightWrist: p(0.71, 0.60),
            .neck:       p(0.53, 0.83),
        ])
        return (you, std)
    }

    /// 4 · 腿没蹬直,缩着 — your right leg stays bent; the reference drives it straight.
    static var legNotExtended: (you: PoseFrame, std: PoseFrame) {
        let you = variant([
            .rightKnee:  p(0.60, 0.40),
            .rightAnkle: p(0.56, 0.24),
        ])
        let std = variant([
            .rightKnee:  p(0.57, 0.36),
            .rightAnkle: p(0.58, 0.11),
        ])
        return (you, std)
    }

    /// 5 · 肩膀歪了,压一边 — your shoulder line tilts; the reference keeps it level.
    static var shoulderTilt: (you: PoseFrame, std: PoseFrame) {
        let you = variant([
            .leftShoulder:  p(0.41, 0.85),
            .rightShoulder: p(0.59, 0.77),
            .neck:          p(0.50, 0.82),
            .nose:          p(0.52, 0.92),
        ])
        let std = variant([
            .leftShoulder:  p(0.41, 0.81),
            .rightShoulder: p(0.59, 0.81),
        ])
        return (you, std)
    }

    private static var base_frame: PoseFrame { frame(base()) }
}
