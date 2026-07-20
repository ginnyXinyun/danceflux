import Foundation

/// A time-ordered run of pose frames sampled from one video.
public struct PoseSequence: Codable, Equatable, Sendable {
    public var frames: [PoseFrame]
    /// Nominal sampling rate the frames were extracted at.
    public var fps: Double

    public init(frames: [PoseFrame], fps: Double) {
        self.frames = frames
        self.fps = fps
    }

    public var count: Int { frames.count }
    public var isEmpty: Bool { frames.isEmpty }

    /// Wall-clock span covered, in seconds.
    public var duration: Double {
        guard let first = frames.first, let last = frames.last else { return 0 }
        return max(0, last.timestamp - first.timestamp)
    }

    public subscript(_ index: Int) -> PoseFrame { frames[index] }
}
