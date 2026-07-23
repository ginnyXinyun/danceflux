import Foundation

/// The skeletal joints we track. Mirrors Vision's `VNHumanBodyPoseObservation.JointName`
/// but lives in Models so the taxonomy doesn't depend on the Vision framework.
public enum JointName: String, Codable, CaseIterable, Sendable {
    case nose, neck
    case leftEye = "left_eye", rightEye = "right_eye"
    case leftEar = "left_ear", rightEar = "right_ear"
    case leftShoulder = "left_shoulder", rightShoulder = "right_shoulder"
    case leftElbow = "left_elbow", rightElbow = "right_elbow"
    case leftWrist = "left_wrist", rightWrist = "right_wrist"
    case root // pelvis / hip center (Vision "root")
    case leftHip = "left_hip", rightHip = "right_hip"
    case leftKnee = "left_knee", rightKnee = "right_knee"
    case leftAnkle = "left_ankle", rightAnkle = "right_ankle"

    /// The left/right counterpart of this joint (used by mirror alignment). Center joints map to themselves.
    public var mirrored: JointName {
        switch self {
        case .leftEye: return .rightEye
        case .rightEye: return .leftEye
        case .leftEar: return .rightEar
        case .rightEar: return .leftEar
        case .leftShoulder: return .rightShoulder
        case .rightShoulder: return .leftShoulder
        case .leftElbow: return .rightElbow
        case .rightElbow: return .leftElbow
        case .leftWrist: return .rightWrist
        case .rightWrist: return .leftWrist
        case .leftHip: return .rightHip
        case .rightHip: return .leftHip
        case .leftKnee: return .rightKnee
        case .rightKnee: return .leftKnee
        case .leftAnkle: return .rightAnkle
        case .rightAnkle: return .leftAnkle
        case .nose, .neck, .root: return self
        }
    }
}

/// A single detected joint: 2D coordinate (Vision convention: origin bottom-left, y up, normalized 0…1
/// after detection, but the models are unit-agnostic) plus a detection confidence in [0, 1].
public struct PosePoint: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var confidence: Double

    public init(x: Double, y: Double, confidence: Double = 1.0) {
        self.x = x
        self.y = y
        self.confidence = confidence
    }
}

/// One frame of a pose: a timestamp (seconds) and the joints detected in it.
public struct PoseFrame: Codable, Equatable, Sendable {
    public var timestamp: Double
    public var joints: [JointName: PosePoint]

    public init(timestamp: Double, joints: [JointName: PosePoint]) {
        self.timestamp = timestamp
        self.joints = joints
    }

    /// The point for a joint, if it was detected.
    public func point(_ joint: JointName) -> PosePoint? { joints[joint] }

    /// A joint counts as "present" when detected with confidence at or above `threshold`.
    public func has(_ joint: JointName, minConfidence threshold: Double = 0.0) -> Bool {
        guard let p = joints[joint] else { return false }
        return p.confidence >= threshold
    }
}
