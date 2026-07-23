import Foundation

// MARK: - Phrase-bank aligned enums
//
// These four enums are the taxonomy the phrase bank is keyed on:
//   key = error_class | body_part | direction | severity
// Raw values MUST stay identical to docs/phrase-bank/schema.md §2 and phrase-bank.json.

/// 错误类别 — 5 classes, each with a priority weight (1 = highest) used for tie-breaking in Top-5 selection.
public enum ErrorClass: String, Codable, CaseIterable, Sendable {
    case missingExtra = "missing_extra"       // 动作漏做/多做
    case amplitude = "amplitude"              // 幅度/伸展不够
    case sequenceTiming = "sequence_timing"   // 发力顺序/衔接
    case angleOrientation = "angle_orientation" // 角度/朝向
    case rhythm = "rhythm"                     // 卡点/节奏

    /// Lower number = higher priority (schema §2.1). Used only for same-score tie-breaks.
    public var priority: Int {
        switch self {
        case .missingExtra: return 1
        case .amplitude: return 2
        case .sequenceTiming: return 3
        case .angleOrientation: return 4
        case .rhythm: return 5
        }
    }
}

/// 身体部位 — Vision 2D 大关节可归纳的部位（无手指/表情）。schema §2.2.
public enum BodyPart: String, Codable, CaseIterable, Sendable {
    case headNeck = "head_neck"
    case shoulder = "shoulder"
    case arm = "arm"
    case elbow = "elbow"
    case wristHand = "wrist_hand"
    case torso = "torso"
    case waist = "waist"
    case hip = "hip"
    case kneeThigh = "knee_thigh"
    case ankleFoot = "ankle_foot"
    case leg = "leg"
    case whole = "whole"
}

/// 方向 — 差异指向哪边。schema §2.3.
public enum Direction: String, Codable, CaseIterable, Sendable {
    case missed = "missed"
    case extra = "extra"
    case under = "under"
    case over = "over"
    case tooHigh = "too_high"
    case tooLow = "too_low"
    case tooIn = "too_in"
    case tooOut = "too_out"
    case tooFront = "too_front"
    case tooBack = "too_back"
    case overTurned = "over_turned"
    case wrongDir = "wrong_dir"
    case tilt = "tilt"
    case wrongLead = "wrong_lead"
    case disconnected = "disconnected"
    case lag = "lag"
    case ahead = "ahead"
    case hold = "hold"
}

/// 差距档位 — 3 档。schema §2.4.
public enum Severity: String, Codable, CaseIterable, Sendable {
    case minor = "minor"       // 轻微
    case moderate = "moderate" // 明显
    case major = "major"       // 严重

    /// Ordinal rank (minor < moderate < major). Handy for sorting and "nearest severity" degradation.
    public var rank: Int {
        switch self {
        case .minor: return 0
        case .moderate: return 1
        case .major: return 2
        }
    }
}
