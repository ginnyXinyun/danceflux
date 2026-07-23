import SwiftUI

// MARK: - Palette
//
// The product's *fixed* palette, straight from the visual spec (danceflux-ui-report.html).
// These do NOT follow the device's light/dark setting — Danceflux is a bright, airy product
// with one deliberately dark "stage" for video playback. The whole app is locked to `.light`
// at the root so these constants always read the way they were designed.

enum Palette {
    // Bright, casual base.
    static let bg       = Color(hex: 0xF4F6F8)   // app background
    static let surface  = Color(hex: 0xFCFDFE)   // cards / bars (near-white, not pure)
    static let text     = Color(hex: 0x1B2229)
    static let muted    = Color(hex: 0x6B7581)
    static let border   = Color(hex: 0xE8ECF0)
    static let cardShadow = Color(hex: 0x1B2540, alpha: 0.08)   // soft, cool-tinted card shadow (not pure black)
    static let lav      = Color(hex: 0x7E82F0)                  // 薰衣草 — ambience glow only

    // Brand pair: you vs. the standard.
    static let you      = Color(hex: 0xFF5A79)   // 玫红 — your take
    static let std      = Color(hex: 0x0FBEA6)   // 青绿 — the reference
    static let youSoft  = Color(hex: 0xFFE6EB)
    static let stdSoft  = Color(hex: 0xD6F4EF)

    // "Fix it toward here" accent.
    static let warn     = Color(hex: 0xF4A020)
    static let warnSoft = Color(hex: 0xFCEBCB)

    // The dark stage.
    static let stage    = Color(hex: 0x0D1015)
    static let stage2   = Color(hex: 0x171E27)

    // Tag text colors (on their *soft* backgrounds).
    static let ampText  = Color(hex: 0x0A8F7E)   // amplitude → teal
    static let missText = Color(hex: 0xC23A55)   // missing/extra → rose
    static let seqText  = Color(hex: 0xB9791A)   // sequence/angle/rhythm → amber

    // On-stage muted text (timecodes, legends).
    static let stageMuted = Color(hex: 0x9FB0C2)
}

// MARK: - Type

extension Font {
    /// Rounded, friendly display type (titles, buttons, tips).
    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    /// Monospaced readouts (timecodes, tags, page numbers).
    static func readout(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

// MARK: - Color hex

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue:  Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Reusable pieces

/// The dark, radial-gradient "stage" surface used for every playback / freeze-frame area.
struct StageBackground: View {
    var cornerRadius: CGFloat = 24
    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                RadialGradient(
                    colors: [Palette.stage2, Palette.stage],
                    center: UnitPoint(x: 0.5, y: 0.08),
                    startRadius: 4,
                    endRadius: 320
                )
            )
            .overlay( // soft top spotlight
                RadialGradient(
                    colors: [Color(hex: 0x7896B4, alpha: 0.16), .clear],
                    center: UnitPoint(x: 0.5, y: 0.06),
                    startRadius: 2,
                    endRadius: 210
                )
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .shadow(color: Color(hex: 0x1B2540, alpha: 0.30), radius: 24, x: 0, y: 16)
    }
}

/// A small numbered circular badge (list index / tip index).
struct IndexBadge: View {
    let number: Int
    var size: CGFloat = 22
    var body: some View {
        Text("\(number)")
            .font(.readout(size * 0.5, .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(Palette.text))
    }
}

/// A rounded pill tag. Neutral by default; the three "category" flavors mirror the spec.
struct TagPill: View {
    enum Style { case neutral, amp, miss, seq }
    let text: String
    var style: Style = .neutral

    var body: some View {
        Text(text)
            .font(.readout(10))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .foregroundStyle(fg)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
            .fixedSize()
    }

    private var fg: Color {
        switch style {
        case .neutral: return Palette.muted
        case .amp:     return Palette.ampText
        case .miss:    return Palette.missText
        case .seq:     return Palette.seqText
        }
    }
    private var bg: Color {
        switch style {
        case .neutral: return Palette.bg
        case .amp:     return Palette.stdSoft
        case .miss:    return Palette.youSoft
        case .seq:     return Palette.warnSoft
        }
    }
    private var stroke: Color {
        style == .neutral ? Palette.border : .clear
    }
}

/// The custom top bar shared by the result screens (spec: back chevron + rounded title + mono
/// subtitle + a pill on the right).
struct TopBar: View {
    let title: String
    let subtitle: String
    var trailing: String
    var onBack: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if let onBack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.rounded(17, .semibold)).foregroundStyle(Palette.text)
                Text(subtitle).font(.system(size: 11.5)).foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(trailing)
                .font(.readout(11))
                .foregroundStyle(Palette.muted)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(
                    Capsule().fill(Palette.surface)
                )
                .overlay(Capsule().stroke(Palette.border, lineWidth: 1))
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }
}

// MARK: - Soft card
//
// The single card surface shared across every bright screen: near-white fill, one faint hairline, and a
// soft, cool-tinted shadow for depth. Replaces the old "white fill + 1px grey border" tool-look so cards
// read as layered paper, not flat boxes.

struct SoftCard: ViewModifier {
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Palette.border.opacity(0.7), lineWidth: 1)
            )
            .shadow(color: Palette.cardShadow, radius: 18, x: 0, y: 10)
    }
}

extension View {
    /// Apply the shared soft-card surface (fill + hairline + soft tinted shadow).
    func softCard(radius: CGFloat = 20) -> some View { modifier(SoftCard(radius: radius)) }
}

// MARK: - Bright ambience
//
// The shared bright background for the whole app, tuned for a premium hex.inc-style feel while staying
// light enough to sit behind real photo covers later. Layers, back to front:
//   1. base    — an off-white vertical wash, cool at the top, faintly warm at the bottom (never flat).
//   2. aurora  — large, organic brand-colour clouds that overlap and blend (`.multiply`), heavily blurred.
//   3. streams — slow diagonal "energy" light ribbons drifting across the page (composio motif).
//   4. grain   — fine film-grain noise for a tactile, analog texture (the quiet premium tell).
//   5. vignette— a whisper of edge darkening to focus the centre.
// Motion (streams) freezes under Reduce Motion; everything else is static. The API is unchanged so every
// screen picks the new look up for free.

struct LightAmbience: View {
    var motion: Bool = false
    var reduceMotion: Bool = false

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            ZStack {
                // 1. base wash
                LinearGradient(colors: [Color(hex: 0xEFF3F8), Color(hex: 0xF7F2F4)],
                               startPoint: .top, endPoint: .bottom)

                // 2. aurora mesh
                AuroraMesh(w: W, h: H)

                // 3. energy streams
                if motion {
                    EnergyStreams(reduceMotion: reduceMotion)
                        .opacity(0.5)
                        .blendMode(.multiply)
                }

                // 4. film grain
                GrainOverlay()
                    .opacity(0.6)
                    .blendMode(.overlay)
                    .allowsHitTesting(false)

                // 5. vignette
                RadialGradient(stops: [.init(color: .clear, location: 0.52),
                                       .init(color: Color(hex: 0x243049, alpha: 0.12), location: 1)],
                               center: UnitPoint(x: 0.5, y: 0.46),
                               startRadius: 0, endRadius: max(W, H) * 0.78)
                    .blendMode(.multiply)
            }
        }
        .ignoresSafeArea()
    }
}

/// Layer 2 — large, soft, overlapping brand-colour clouds. Multiply-blended so they tint the paper like
/// aurora rather than sitting on top; positions are irregular so it never reads as a tidy corner-glow grid.
private struct AuroraMesh: View {
    let w: CGFloat
    let h: CGFloat

    private var blobs: [(c: Color, x: CGFloat, y: CGFloat, r: CGFloat, op: Double)] {
        [
            (Palette.std,          0.08, 0.02, 1.20, 0.26),  // mint, top-left
            (Palette.lav,          1.00, 0.10, 1.10, 0.24),  // lavender, top-right
            (Color(hex: 0x7FB4F5), 0.82, 0.52, 0.95, 0.16),  // sky, mid-right
            (Palette.you,          0.16, 0.98, 1.25, 0.22),  // rose, bottom-left
            (Color(hex: 0xFFC39E), 0.92, 1.04, 1.05, 0.16),  // peach, bottom-right
        ]
    }

    var body: some View {
        ZStack {
            ForEach(Array(blobs.enumerated()), id: \.offset) { _, b in
                RadialGradient(colors: [b.c.opacity(b.op), .clear],
                               center: UnitPoint(x: b.x, y: b.y),
                               startRadius: 0, endRadius: w * b.r)
            }
        }
        .blur(radius: 58)
        .blendMode(.multiply)
    }
}

/// Layer 3 — slow diagonal "energy streams": soft feathered light ribbons crossing the page at an angle,
/// each drifting perpendicular to itself. Multiply-tinted so on the bright paper they read as gentle
/// coloured beams. Deterministic from time; freezes under Reduce Motion.
private struct EnergyStreams: View {
    let reduceMotion: Bool

    // (base offset across the diagonal, colour, thickness fraction of the diagonal, drift speed)
    private static let bands: [(off: CGFloat, c: Color, th: CGFloat, sp: CGFloat)] = [
        (0.14, Color(hex: 0x2FCBB0), 0.16, 0.013),  // mint
        (0.40, Color(hex: 0x7C6BF0), 0.20, 0.009),  // violet
        (0.66, Color(hex: 0xFF6E85), 0.17, 0.011),  // rose
        (0.88, Color(hex: 0x4E93E6), 0.24, 0.007),  // sky
    ]
    private static let angle = -0.52   // radians, ≈ -30°

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                draw(ctx, size, tl.date.timeIntervalSinceReferenceDate)
            }
            .blur(radius: 26)
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, _ time: Double) {
        let W = size.width, H = size.height
        guard W > 1, H > 1 else { return }
        let diag = hypot(W, H)
        let span: CGFloat = 1.5

        for band in Self.bands {
            var p = (band.off + CGFloat(time) * band.sp).truncatingRemainder(dividingBy: span)
            if p < 0 { p += span }
            let n = p - 0.25                       // travels a little past both edges
            let thickness = band.th * diag
            let yOff = (n - 0.5) * diag * 1.2

            var g = ctx
            g.translateBy(x: W / 2, y: H / 2)
            g.rotate(by: .radians(Self.angle))

            let rect = CGRect(x: -diag, y: yOff - thickness / 2, width: diag * 2, height: thickness)
            let grad = Gradient(stops: [
                .init(color: band.c.opacity(0),   location: 0),
                .init(color: band.c.opacity(0.5), location: 0.5),
                .init(color: band.c.opacity(0),   location: 1),
            ])
            g.fill(Path(roundedRect: rect, cornerRadius: 0),
                   with: .linearGradient(grad,
                                         startPoint: CGPoint(x: 0, y: rect.minY),
                                         endPoint:   CGPoint(x: 0, y: rect.maxY)))
        }
    }
}

/// Layer 4 — fine film grain. A deterministic scatter of tiny light/dark specks, drawn once and cached,
/// giving the flat gradients a tactile analog texture (the quiet premium tell of sites like hex.inc).
private struct GrainOverlay: View {
    var body: some View {
        Canvas { ctx, size in
            guard size.width > 1, size.height > 1 else { return }
            var rng = SplitMix64(seed: 0x1234_5678_9ABC_DEF0)
            let count = Int(size.width * size.height / 120)
            for _ in 0..<count {
                let x = CGFloat(rng.unit()) * size.width
                let y = CGFloat(rng.unit()) * size.height
                let bright = rng.unit() > 0.5
                let a = 0.025 + rng.unit() * 0.055
                let c: Color = bright ? .white : Color(hex: 0x0E1116)
                ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: 1.1, height: 1.1), cornerRadius: 0),
                         with: .color(c.opacity(a)))
            }
        }
        .drawingGroup()
    }
}

/// Small deterministic PRNG so the grain is identical every render (no shimmering).
private struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) * (1.0 / 9_007_199_254_740_992.0) }
}
