import SwiftUI
import DancefluxCore

// MARK: - Plain-language Chinese labels for the DancefluxCore taxonomy.
//
// DancefluxCore keeps an English, phrase-bank-keyed taxonomy (ErrorClass / BodyPart / Direction /
// Severity). The UI never shows raw enum values — it shows friendly Chinese. This file is the only
// place that translation lives.

extension BodyPart {
    var zh: String {
        switch self {
        case .headNeck:  return "头颈"
        case .shoulder:  return "肩"
        case .arm:       return "手臂"
        case .elbow:     return "手肘"
        case .wristHand: return "手腕"
        case .torso:     return "上身"
        case .waist:     return "腰"
        case .hip:       return "胯"
        case .kneeThigh: return "大腿"
        case .ankleFoot: return "脚踝"
        case .leg:       return "腿"
        case .whole:     return "整体"
        }
    }
}

extension ErrorClass {
    /// Short category noun used on tags ("幅度·明显" etc.).
    var zh: String {
        switch self {
        case .missingExtra:    return "漏做"
        case .amplitude:       return "幅度"
        case .sequenceTiming:  return "发力顺序"
        case .angleOrientation:return "角度"
        case .rhythm:          return "节奏"
        }
    }

    /// Which of the three spec tag flavors this class paints as.
    var tagStyle: TagPill.Style {
        switch self {
        case .missingExtra:     return .miss
        case .amplitude:        return .amp
        case .sequenceTiming,
             .angleOrientation,
             .rhythm:           return .seq
        }
    }
}

extension Severity {
    var zh: String {
        switch self {
        case .minor:    return "轻微"
        case .moderate: return "明显"
        case .major:    return "严重"
        }
    }
}

extension Direction {
    var zh: String {
        switch self {
        case .missed:       return "漏做"
        case .extra:        return "多做"
        case .under:        return "幅度不足"
        case .over:         return "幅度过大"
        case .tooHigh:      return "偏高"
        case .tooLow:       return "偏低"
        case .tooIn:        return "偏内"
        case .tooOut:       return "偏外"
        case .tooFront:     return "偏前"
        case .tooBack:      return "偏后"
        case .overTurned:   return "转过头"
        case .wrongDir:     return "方向反了"
        case .tilt:         return "歪了"
        case .wrongLead:    return "发力顺序反了"
        case .disconnected: return "衔接断了"
        case .lag:          return "慢了半拍"
        case .ahead:        return "抢拍了"
        case .hold:         return "该停没停"
        }
    }
}

// MARK: - Small formatting helpers

enum Fmt {
    /// mm:ss for a time in seconds.
    static func time(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
