import Foundation

/// Tunable thresholds for turning a measured difference into an (error_class, direction, severity).
///
/// Everything the classifier keys off lives here — NOT hardcoded in the engine — so content/tuning
/// can be adjusted without touching logic (schema §2.4: "阈值全部放在管线配置里").
public struct DiffConfig: Sendable {

    // MARK: Reporting gate
    /// A body part whose normalized difference is below this is considered "good enough" and not reported.
    public var reportThreshold: Double
    /// A joint detected below this confidence is treated as missing.
    public var missingConfidence: Double

    // MARK: Angle class (angle_orientation) — degrees
    public var angleMinorMaxDegrees: Double      // ≤ this → minor
    public var angleModerateMaxDegrees: Double   // ≤ this → moderate, else major
    /// Minimum angle error to report an angle problem at all.
    public var angleReportMinDegrees: Double

    // MARK: Amplitude class — "to-position ratio" (user reach / reference reach)
    /// Ratio ≥ this counts as essentially on target (no problem).
    public var amplitudeOnTargetRatio: Double    // e.g. 0.95
    public var amplitudeMinorMinRatio: Double    // [minorMin, onTarget) → minor  (e.g. 0.80)
    public var amplitudeModerateMinRatio: Double // [moderateMin, minorMin) → moderate (e.g. 0.50); below → major
    /// How far over 1.0 the ratio must go before we flag "over" (幅度过大).
    public var amplitudeOverTolerance: Double    // e.g. 0.15 → ratio > 1.15 is "over"

    // MARK: missing_extra
    /// A "half-done" move (present but tiny) can be softened from major to moderate at this ratio.
    public var missingHalfDoneRatio: Double

    public init(
        reportThreshold: Double = 0.06,
        missingConfidence: Double = 0.15,
        angleMinorMaxDegrees: Double = 12,
        angleModerateMaxDegrees: Double = 25,
        angleReportMinDegrees: Double = 6,
        amplitudeOnTargetRatio: Double = 0.95,
        amplitudeMinorMinRatio: Double = 0.80,
        amplitudeModerateMinRatio: Double = 0.50,
        amplitudeOverTolerance: Double = 0.15,
        missingHalfDoneRatio: Double = 0.35
    ) {
        self.reportThreshold = reportThreshold
        self.missingConfidence = missingConfidence
        self.angleMinorMaxDegrees = angleMinorMaxDegrees
        self.angleModerateMaxDegrees = angleModerateMaxDegrees
        self.angleReportMinDegrees = angleReportMinDegrees
        self.amplitudeOnTargetRatio = amplitudeOnTargetRatio
        self.amplitudeMinorMinRatio = amplitudeMinorMinRatio
        self.amplitudeModerateMinRatio = amplitudeModerateMinRatio
        self.amplitudeOverTolerance = amplitudeOverTolerance
        self.missingHalfDoneRatio = missingHalfDoneRatio
    }

    /// Default thresholds. Values are placeholder calibrations (schema §2.4) pending real-video tuning.
    public static let `default` = DiffConfig()
}
