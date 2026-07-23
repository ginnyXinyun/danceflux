import Foundation

/// An aggregated, per-body-part measurement summarizing how the user differs from the reference
/// for one body part over a time window. This is the intermediate the classifier consumes — it
/// decouples "how we measure joints" from "how we label the error".
public struct BodyPartMeasurement: Sendable {
    public var bodyPart: BodyPart
    public var startTime: Double
    public var endTime: Double

    /// Was the part meaningfully present in each take? Drives missing/extra detection.
    public var presentInReference: Bool
    public var presentInUser: Bool

    /// Mean torso-normalized positional gap of this part's joints (the generic "how far off" number).
    public var normalizedDistance: Double

    /// For amplitude-type parts (arm/leg…): user reach ÷ reference reach. 1.0 = on target.
    public var reachRatio: Double?

    /// For angle-type parts (torso lean, shoulder tilt…): |user angle − reference angle| in degrees.
    public var angleErrorDegrees: Double?

    /// Sign of the vertical difference (user − reference) at the part's endpoint: + = user is higher.
    public var verticalSign: Double
    /// Sign of the horizontal/outward difference (user − reference): + = user is more outward.
    public var horizontalSign: Double

    public init(
        bodyPart: BodyPart,
        startTime: Double,
        endTime: Double,
        presentInReference: Bool = true,
        presentInUser: Bool = true,
        normalizedDistance: Double = 0,
        reachRatio: Double? = nil,
        angleErrorDegrees: Double? = nil,
        verticalSign: Double = 0,
        horizontalSign: Double = 0
    ) {
        self.bodyPart = bodyPart
        self.startTime = startTime
        self.endTime = endTime
        self.presentInReference = presentInReference
        self.presentInUser = presentInUser
        self.normalizedDistance = normalizedDistance
        self.reachRatio = reachRatio
        self.angleErrorDegrees = angleErrorDegrees
        self.verticalSign = verticalSign
        self.horizontalSign = horizontalSign
    }
}

/// Turns aligned pose sequences into classified `ProblemPoint`s.
///
/// The pipeline is: (already normalized + mirror-aligned + time-aligned) → per-part measurements
/// → `classify` → problems. `classify` is the pure, unit-tested core; `analyze` wires up the
/// measurement extraction for the parts we currently support.
public enum DiffEngine {

    // MARK: - Classification (pure core)

    /// Classify one measurement into a problem, or nil if it's within tolerance (nothing to report).
    public static func classify(_ m: BodyPartMeasurement, config: DiffConfig = .default) -> ProblemPoint? {

        // 1) Missing / extra — a whole move done or skipped (schema §2.1 highest priority).
        if m.presentInReference && !m.presentInUser {
            // Reference did it, user didn't. If the user did a fraction, soften to moderate.
            let severity: Severity = (m.reachRatio ?? 0) >= config.missingHalfDoneRatio ? .moderate : .major
            return problem(m, .missingExtra, .missed, severity, delta: 1.0, config: config)
        }
        if !m.presentInReference && m.presentInUser {
            return problem(m, .missingExtra, .extra, .major, delta: 1.0, config: config)
        }
        guard m.presentInReference && m.presentInUser else { return nil }

        // 2) Amplitude — did the move reach its full extent?
        if let ratio = m.reachRatio {
            if ratio < config.amplitudeOnTargetRatio {
                let severity: Severity
                if ratio >= config.amplitudeMinorMinRatio { severity = .minor }
                else if ratio >= config.amplitudeModerateMinRatio { severity = .moderate }
                else { severity = .major }
                let delta = 1.0 - ratio
                if delta < config.reportThreshold { /* fall through to angle/generic */ }
                else { return problem(m, .amplitude, .under, severity, delta: delta, config: config) }
            } else if ratio > 1.0 + config.amplitudeOverTolerance {
                // Overshoot: severity scales with how far past tolerance.
                let over = ratio - 1.0
                let severity: Severity = over > 0.6 ? .major : (over > 0.3 ? .moderate : .minor)
                return problem(m, .amplitude, .over, severity, delta: over, config: config)
            }
        }

        // 3) Angle / orientation.
        if let angle = m.angleErrorDegrees, angle >= config.angleReportMinDegrees {
            let severity: Severity
            if angle <= config.angleMinorMaxDegrees { severity = .minor }
            else if angle <= config.angleModerateMaxDegrees { severity = .moderate }
            else { severity = .major }
            let direction = angleDirection(m)
            return problem(m, .angleOrientation, direction, severity, delta: angle, config: config)
        }

        // 4) Generic positional gap fallback (amplitude/under is the safest catch-all label).
        if m.normalizedDistance >= config.reportThreshold {
            let severity: Severity
            if m.normalizedDistance < config.reportThreshold * 2 { severity = .minor }
            else if m.normalizedDistance < config.reportThreshold * 4 { severity = .moderate }
            else { severity = .major }
            return problem(m, .amplitude, .under, severity, delta: m.normalizedDistance, config: config)
        }

        return nil
    }

    /// Pick an angle-error direction from the measurement's dominant sign.
    private static func angleDirection(_ m: BodyPartMeasurement) -> Direction {
        if abs(m.verticalSign) >= abs(m.horizontalSign) {
            if m.verticalSign > 0 { return .tooHigh }
            if m.verticalSign < 0 { return .tooLow }
        }
        if m.horizontalSign > 0 { return .tooOut }
        if m.horizontalSign < 0 { return .tooIn }
        return .tilt
    }

    private static func problem(
        _ m: BodyPartMeasurement,
        _ ec: ErrorClass,
        _ dir: Direction,
        _ sev: Severity,
        delta: Double,
        config: DiffConfig
    ) -> ProblemPoint {
        ProblemPoint(
            errorClass: ec,
            bodyPart: m.bodyPart,
            direction: dir,
            severity: sev,
            startTime: m.startTime,
            endTime: m.endTime,
            metricDelta: delta
        )
    }

    // MARK: - Sequence analysis

    /// Analyze two aligned, normalized sequences into problems.
    ///
    /// If `alignment` is nil, frames are compared by index (user[i] vs reference[i]). Currently
    /// extracts amplitude for arms & legs and lean angle for the torso, plus presence — enough to
    /// exercise the full pipeline. TODO: elbow/knee flexion angles, shoulder tilt, sequence_timing
    /// (relative onset ordering), rhythm (residual after audio alignment).
    public static func analyze(
        reference: PoseSequence,
        user: PoseSequence,
        alignment: FrameAlignment? = nil,
        config: DiffConfig = .default
    ) -> [ProblemPoint] {
        let pairs = framePairs(reference: reference, user: user, alignment: alignment)
        guard !pairs.isEmpty else { return [] }

        var measurements: [BodyPartMeasurement] = []
        if let arm = amplitudeMeasurement(.arm, reachJoints: armReach, pairs: pairs, config: config) {
            measurements.append(arm)
        }
        if let leg = amplitudeMeasurement(.leg, reachJoints: legReach, pairs: pairs, config: config) {
            measurements.append(leg)
        }
        if let torso = torsoAngleMeasurement(pairs: pairs) {
            measurements.append(torso)
        }

        return measurements.compactMap { classify($0, config: config) }
    }

    // MARK: - Measurement extraction

    private typealias FramePair = (ref: PoseFrame, usr: PoseFrame)

    private static func framePairs(reference: PoseSequence, user: PoseSequence, alignment: FrameAlignment?) -> [FramePair] {
        var pairs: [FramePair] = []
        if let alignment {
            for (i, usr) in user.frames.enumerated() {
                let refIdx = alignment.referenceFrameIndex(forUserFrame: i, fps: user.fps)
                guard refIdx >= 0, refIdx < reference.count else { continue }
                pairs.append((reference[refIdx], usr))
            }
        } else {
            let n = min(reference.count, user.count)
            for i in 0..<n { pairs.append((reference[i], user[i])) }
        }
        return pairs
    }

    /// Mean reach (shoulder→wrist) across both arms, averaged over frames where it's measurable.
    private static func armReach(_ f: PoseFrame) -> Double? {
        meanReach(f, [(.leftShoulder, .leftWrist), (.rightShoulder, .rightWrist)])
    }

    /// Mean reach (hip→ankle) across both legs.
    private static func legReach(_ f: PoseFrame) -> Double? {
        meanReach(f, [(.leftHip, .leftAnkle), (.rightHip, .rightAnkle)])
    }

    private static func meanReach(_ f: PoseFrame, _ segments: [(JointName, JointName)]) -> Double? {
        var total = 0.0
        var n = 0
        for (a, b) in segments {
            guard let pa = f.point(a), let pb = f.point(b) else { continue }
            total += Geometry.distance(pa, pb)
            n += 1
        }
        return n > 0 ? total / Double(n) : nil
    }

    private static func amplitudeMeasurement(
        _ part: BodyPart,
        reachJoints reach: (PoseFrame) -> Double?,
        pairs: [FramePair],
        config: DiffConfig
    ) -> BodyPartMeasurement? {
        var refTotal = 0.0, usrTotal = 0.0, n = 0.0
        var refPresent = false, usrPresent = false
        for (ref, usr) in pairs {
            if let r = reach(ref) { refTotal += r; refPresent = true }
            if let u = reach(usr) { usrTotal += u; usrPresent = true }
            if reach(ref) != nil, reach(usr) != nil { n += 1 }
        }
        guard refPresent || usrPresent else { return nil }
        let start = pairs.first?.usr.timestamp ?? 0
        let end = pairs.last?.usr.timestamp ?? start
        var m = BodyPartMeasurement(bodyPart: part, startTime: start, endTime: end,
                                    presentInReference: refPresent, presentInUser: usrPresent)
        if n > 0 {
            let refReach = refTotal / n
            let usrReach = usrTotal / n
            if refReach > 1e-9 {
                m.reachRatio = usrReach / refReach
                m.normalizedDistance = abs(refReach - usrReach)
            }
        }
        return m
    }

    /// Torso lean angle (shoulderCenter relative to hipCenter) difference between takes.
    private static func torsoAngleMeasurement(pairs: [FramePair]) -> BodyPartMeasurement? {
        var total = 0.0, n = 0.0
        var vSign = 0.0, hSign = 0.0
        for (ref, usr) in pairs {
            guard
                let refHip = PoseNormalizer.hipCenter(ref), let refSh = PoseNormalizer.shoulderCenter(ref),
                let usrHip = PoseNormalizer.hipCenter(usr), let usrSh = PoseNormalizer.shoulderCenter(usr)
            else { continue }
            let refAngle = Geometry.angleFromVertical(from: refHip, to: refSh)
            let usrAngle = Geometry.angleFromVertical(from: usrHip, to: usrSh)
            total += Geometry.angularDifference(refAngle, usrAngle)
            hSign += (usrSh.x - usrHip.x) - (refSh.x - refHip.x)
            vSign += (usrSh.y - usrHip.y) - (refSh.y - refHip.y)
            n += 1
        }
        guard n > 0 else { return nil }
        let start = pairs.first?.usr.timestamp ?? 0
        let end = pairs.last?.usr.timestamp ?? start
        var m = BodyPartMeasurement(bodyPart: .torso, startTime: start, endTime: end)
        m.angleErrorDegrees = total / n
        m.verticalSign = vSign
        m.horizontalSign = hSign
        return m
    }
}
