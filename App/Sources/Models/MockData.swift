import SwiftUI
import DancefluxCore

// MARK: - View model
//
// Pairs a *real* DancefluxCore `ProblemPoint` (the thing the pipeline actually emits) with the
// UI-only extras a screen needs: the freeze-frame poses to overlay, which joint the arrow points
// at, and a couple of pre-formatted display strings. Keeping `ProblemPoint` pristine means the day
// we swap mock data for `DancefluxPipeline.analyze(...)` output, only the pose/joint fields need wiring.

struct MockProblem: Identifiable {
    let id = UUID()

    /// The genuine engine output (classification + timing + metric + coaching phrase).
    let point: ProblemPoint

    /// Longer, plain-language elaboration shown on the "看这段" tip card.
    let detail: String

    /// Display label for the body part, allowed to add a side the enum can't carry (e.g. 左手臂).
    let bodyPartLabel: String

    /// Pre-formatted "差 20°" style delta chip (nil when a raw number wouldn't help the user).
    let deltaLabel: String?

    /// Where on the 0…1 timeline this problem's marker sits.
    let timelinePosition: Double

    /// Freeze-frame skeletons to overlay in the detail stage.
    let youPose: PoseFrame
    let stdPose: PoseFrame

    /// The joint the orange "往这改" arrow originates from (and circles).
    let highlightJoint: JointName

    // Convenience passthroughs.
    var title: String { point.phrase ?? "" }
    var categoryTag: String { "\(point.errorClass.zh)·\(point.severity.zh)" }
    var tagStyle: TagPill.Style { point.errorClass.tagStyle }
    var timecode: String { Fmt.time(point.startTime) }
}

// MARK: - The sample session

enum MockData {

    static let sessionTitle    = "你的翻跳"
    static let sessionSubtitle = "APT · 副歌 20s"
    static let duration: Double = 20
    /// Current playhead used for the scrubber fill (0…1).
    static let playhead: Double = 0.42

    static let problems: [MockProblem] = [
        {
            let poses = SamplePose.armUnderReach
            return MockProblem(
                point: ProblemPoint(
                    errorClass: .amplitude, bodyPart: .arm, direction: .under, severity: .moderate,
                    startTime: 7, endTime: 8.2, metricDelta: 20,
                    phrase: "左手臂没抬到位", phraseKey: "amplitude|arm|under|moderate"
                ),
                detail: "手臂没抬到该有的高度,再往上送一截,打开到跟标准一样高,线条一下就拉长了。",
                bodyPartLabel: "左手臂",
                deltaLabel: "差 20°",
                timelinePosition: 0.14,
                youPose: poses.you, stdPose: poses.std, highlightJoint: .leftWrist
            )
        }(),
        {
            let poses = SamplePose.missingTurn
            return MockProblem(
                point: ProblemPoint(
                    errorClass: .missingExtra, bodyPart: .whole, direction: .missed, severity: .major,
                    startTime: 9.4, endTime: 10.6, metricDelta: 1.0,
                    phrase: "这拍少了个转身", phraseKey: "missing_extra|whole|missed|major"
                ),
                detail: "这一拍标准里有一个转身把身体打开,你直接跳过了。跟着重心走,肩膀先带出去,身体自然转过来。",
                bodyPartLabel: "整体",
                deltaLabel: nil,
                timelinePosition: 0.33,
                youPose: poses.you, stdPose: poses.std, highlightJoint: .rightShoulder
            )
        }(),
        {
            let poses = SamplePose.waistLead
            return MockProblem(
                point: ProblemPoint(
                    errorClass: .sequenceTiming, bodyPart: .waist, direction: .wrongLead, severity: .moderate,
                    startTime: 12.1, endTime: 13.0, metricDelta: 0.32,
                    phrase: "该用腰带,你用手甩了", phraseKey: "sequence_timing|waist|wrong_lead|moderate"
                ),
                detail: "这个动作的力是从腰上来的,你直接用手甩,所以看着散。先转腰,让胯把手臂带出去,力就顺了。",
                bodyPartLabel: "腰",
                deltaLabel: nil,
                timelinePosition: 0.52,
                youPose: poses.you, stdPose: poses.std, highlightJoint: .rightWrist
            )
        }(),
        {
            let poses = SamplePose.legNotExtended
            return MockProblem(
                point: ProblemPoint(
                    errorClass: .amplitude, bodyPart: .leg, direction: .under, severity: .moderate,
                    startTime: 15.0, endTime: 15.8, metricDelta: 0.18,
                    phrase: "腿没蹬直,缩着", phraseKey: "amplitude|leg|under|moderate"
                ),
                detail: "右腿收着没蹬开,整个人看起来矮了一截。落地那下把腿蹬直,力顶到脚底,线条就撑起来了。",
                bodyPartLabel: "右腿",
                deltaLabel: "差 15°",
                timelinePosition: 0.71,
                youPose: poses.you, stdPose: poses.std, highlightJoint: .rightAnkle
            )
        }(),
        {
            let poses = SamplePose.shoulderTilt
            return MockProblem(
                point: ProblemPoint(
                    errorClass: .angleOrientation, bodyPart: .shoulder, direction: .tilt, severity: .minor,
                    startTime: 17.6, endTime: 18.4, metricDelta: 8,
                    phrase: "肩膀歪了,压一边", phraseKey: "angle_orientation|shoulder|tilt|minor"
                ),
                detail: "肩膀往一边压下去了,两边不平。想着把两个肩尖拉到一条水平线上,头顶轻轻往上带。",
                bodyPartLabel: "肩",
                deltaLabel: "差 8°",
                timelinePosition: 0.88,
                youPose: poses.you, stdPose: poses.std, highlightJoint: .rightShoulder
            )
        }(),
    ]
}
