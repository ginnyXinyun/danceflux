import Foundation

#if canImport(Vision)
import Vision
import CoreGraphics

#if canImport(AVFoundation)
import AVFoundation
#endif

/// Wraps Vision's `VNDetectHumanBodyPoseRequest` to turn images / videos into `PoseSequence`s.
///
/// The Vision call is written out and compiles on macOS and iOS; running it against real video is
/// left for on-device testing (Vision needs actual pixel data and, ideally, the Neural Engine).
@available(iOS 16.0, macOS 13.0, *)
public struct PoseEstimator {

    public init() {}

    /// Detect the body pose in a single image → one `PoseFrame` (nil if no body is found).
    /// Coordinates follow Vision's convention: normalized [0, 1], origin bottom-left, y up.
    public func estimate(cgImage: CGImage, timestamp: Double = 0) throws -> PoseFrame? {
        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])
        guard let observation = (request.results as [VNHumanBodyPoseObservation]?)?.first else {
            return nil
        }
        return Self.frame(from: observation, timestamp: timestamp)
    }

    /// Convert a Vision observation into our `PoseFrame`, mapping recognized joints and confidences.
    static func frame(from observation: VNHumanBodyPoseObservation, timestamp: Double) -> PoseFrame {
        var joints: [JointName: PosePoint] = [:]
        let recognized = (try? observation.recognizedPoints(.all)) ?? [:]
        for (visionName, ours) in Self.jointMap {
            guard let point = recognized[visionName], point.confidence > 0 else { continue }
            joints[ours] = PosePoint(
                x: Double(point.location.x),
                y: Double(point.location.y),
                confidence: Double(point.confidence)
            )
        }
        return PoseFrame(timestamp: timestamp, joints: joints)
    }

    /// Vision joint name → our `JointName`.
    static let jointMap: [VNHumanBodyPoseObservation.JointName: JointName] = [
        .nose: .nose, .neck: .neck,
        .leftEye: .leftEye, .rightEye: .rightEye,
        .leftEar: .leftEar, .rightEar: .rightEar,
        .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder,
        .leftElbow: .leftElbow, .rightElbow: .rightElbow,
        .leftWrist: .leftWrist, .rightWrist: .rightWrist,
        .root: .root,
        .leftHip: .leftHip, .rightHip: .rightHip,
        .leftKnee: .leftKnee, .rightKnee: .rightKnee,
        .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle,
    ]

    #if canImport(AVFoundation)
    /// Sample a video at `fps` and run pose detection on each sampled frame → `PoseSequence`.
    ///
    /// TODO: this uses per-frame `copyCGImage` sampling for clarity; for production, migrate to the
    /// async `AVAssetImageGenerator.images(for:)` stream and consider batching on a background queue.
    public func estimate(videoURL: URL, fps: Double = 30) async throws -> PoseSequence {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let durationSeconds = try await CMTimeGetSeconds(asset.load(.duration))
        guard durationSeconds.isFinite, durationSeconds > 0, fps > 0 else {
            return PoseSequence(frames: [], fps: fps)
        }

        var frames: [PoseFrame] = []
        let step = 1.0 / fps
        var t = 0.0
        while t < durationSeconds {
            let cmTime = CMTime(seconds: t, preferredTimescale: 600)
            if let cgImage = try? await generator.image(at: cmTime).image,
               let frame = try estimate(cgImage: cgImage, timestamp: t) {
                frames.append(frame)
            }
            t += step
        }
        return PoseSequence(frames: frames, fps: fps)
    }
    #endif
}

#endif
