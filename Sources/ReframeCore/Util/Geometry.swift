import Foundation

/// Small 2D vector helpers used across normalization / mirror / diff.
public enum Geometry {

    public static func distance(_ a: PosePoint, _ b: PosePoint) -> Double {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    public static func midpoint(_ a: PosePoint, _ b: PosePoint) -> PosePoint {
        PosePoint(
            x: (a.x + b.x) / 2,
            y: (a.y + b.y) / 2,
            confidence: min(a.confidence, b.confidence)
        )
    }

    /// Signed angle of vector (from → to) relative to the +x axis, in degrees, range (-180, 180].
    public static func angleDegrees(from origin: PosePoint, to target: PosePoint) -> Double {
        atan2(target.y - origin.y, target.x - origin.x) * 180 / .pi
    }

    /// Angle of a limb vector relative to vertical (the +y axis), in degrees. 0 = straight up.
    public static func angleFromVertical(from origin: PosePoint, to target: PosePoint) -> Double {
        atan2(target.x - origin.x, target.y - origin.y) * 180 / .pi
    }

    /// Smallest absolute difference between two angles (degrees), accounting for wraparound.
    public static func angularDifference(_ a: Double, _ b: Double) -> Double {
        var d = (a - b).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return abs(d)
    }
}
