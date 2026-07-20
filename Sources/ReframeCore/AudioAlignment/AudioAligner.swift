import Foundation

/// A mono audio buffer.
public struct AudioSignal: Sendable {
    public var samples: [Float]
    public var sampleRate: Double

    public init(samples: [Float], sampleRate: Double) {
        self.samples = samples
        self.sampleRate = sampleRate
    }
}

/// The time mapping between two takes of the same routine (same song, same tempo → constant offset).
public struct FrameAlignment: Sendable {
    /// Positive means the user take starts later than the reference: user time t corresponds to
    /// reference time (t − offsetSeconds).
    public var offsetSeconds: Double
    /// The cross-correlation lag in envelope samples (for debugging / refinement).
    public var lagSamples: Int
    /// Normalized correlation score at the chosen lag, in [-1, 1]. Higher = more confident.
    public var score: Double

    public init(offsetSeconds: Double, lagSamples: Int, score: Double) {
        self.offsetSeconds = offsetSeconds
        self.lagSamples = lagSamples
        self.score = score
    }

    /// Map a user-video frame index to the corresponding reference-video frame index.
    public func referenceFrameIndex(forUserFrame userFrame: Int, fps: Double) -> Int {
        let userTime = Double(userFrame) / fps
        let refTime = userTime - offsetSeconds
        return Int((refTime * fps).rounded())
    }
}

/// Aligns two audio takes by finding the time offset that best lines them up.
///
/// Basic version: build a coarse amplitude envelope for each signal, then normalized
/// cross-correlation over a bounded lag range to find the best shift. Same song at the same tempo
/// gives a clean single-peak correlation. Good enough to seed frame alignment.
///
/// TODO (refinement): sub-sample interpolation around the peak; FFT-based correlation for long
/// clips (currently O(n·lags)); onset/beat-based alignment for robustness to loudness differences;
/// piecewise offset if tempo drifts.
public enum AudioAligner {

    /// Downsampled RMS envelope. `windowMs` sets the envelope hop; smaller = finer but slower.
    public static func envelope(_ signal: AudioSignal, windowMs: Double = 20) -> [Float] {
        guard signal.sampleRate > 0, !signal.samples.isEmpty else { return [] }
        let window = max(1, Int(signal.sampleRate * windowMs / 1000))
        var env: [Float] = []
        env.reserveCapacity(signal.samples.count / window + 1)
        var i = 0
        while i < signal.samples.count {
            let end = min(i + window, signal.samples.count)
            var sum: Float = 0
            for j in i..<end { sum += signal.samples[j] * signal.samples[j] }
            let rms = (sum / Float(end - i)).squareRoot()
            env.append(rms)
            i += window
        }
        return env
    }

    /// Best lag (in envelope samples) of `user` relative to `reference`.
    /// For each candidate lag we take the overlapping segment and compute the zero-mean normalized
    /// (cosine) correlation, which peaks near 1.0 at the true alignment. A minimum-overlap guard
    /// avoids spurious high scores from tiny tail overlaps at extreme lags. Returns (lag, score in [-1, 1]).
    public static func bestLag(referenceEnvelope ref: [Float], userEnvelope usr: [Float], maxLag: Int) -> (lag: Int, score: Double) {
        guard !ref.isEmpty, !usr.isEmpty else { return (0, 0) }
        let limit = min(maxLag, max(ref.count, usr.count))
        let minOverlap = max(1, min(ref.count, usr.count) / 2)
        var bestLag = 0
        var bestScore = -Double.greatestFiniteMagnitude
        for lag in -limit...limit {
            var xs: [Double] = []
            var ys: [Double] = []
            for i in 0..<usr.count {
                let j = i + lag
                guard j >= 0, j < ref.count else { continue }
                xs.append(Double(usr[i]))
                ys.append(Double(ref[j]))
            }
            guard xs.count >= minOverlap else { continue }
            let score = cosineZeroMean(xs, ys)
            if score > bestScore {
                bestScore = score
                bestLag = lag
            }
        }
        return (bestLag, bestScore == -Double.greatestFiniteMagnitude ? 0 : bestScore)
    }

    /// Full alignment from two raw signals.
    public static func align(reference: AudioSignal, user: AudioSignal, windowMs: Double = 20, maxLagSeconds: Double = 5) -> FrameAlignment {
        let refEnv = envelope(reference, windowMs: windowMs)
        let usrEnv = envelope(user, windowMs: windowMs)
        let maxLag = Int((maxLagSeconds * 1000 / windowMs).rounded())
        let (lag, score) = bestLag(referenceEnvelope: refEnv, userEnvelope: usrEnv, maxLag: maxLag)
        let secondsPerEnvSample = windowMs / 1000
        return FrameAlignment(
            offsetSeconds: Double(lag) * secondsPerEnvSample,
            lagSamples: lag,
            score: score
        )
    }

    // MARK: - Helpers

    /// Zero-mean normalized correlation (cosine similarity of the mean-subtracted vectors) in [-1, 1].
    private static func cosineZeroMean(_ x: [Double], _ y: [Double]) -> Double {
        guard x.count == y.count, !x.isEmpty else { return 0 }
        let n = Double(x.count)
        let mx = x.reduce(0, +) / n
        let my = y.reduce(0, +) / n
        var dot = 0.0, nx = 0.0, ny = 0.0
        for i in x.indices {
            let a = x[i] - mx
            let b = y[i] - my
            dot += a * b
            nx += a * a
            ny += b * b
        }
        let denom = (nx * ny).squareRoot()
        return denom > 1e-12 ? dot / denom : 0
    }
}
