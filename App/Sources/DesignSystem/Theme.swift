import SwiftUI

// MARK: - Palette
//
// The product's *fixed* palette, straight from the visual spec (reframe-ui-report.html).
// These do NOT follow the device's light/dark setting — 对帧 Reframe is a bright, airy product
// with one deliberately dark "stage" for video playback. The whole app is locked to `.light`
// at the root so these constants always read the way they were designed.

enum Palette {
    // Bright, casual base.
    static let bg       = Color(hex: 0xF4F6F8)   // app background
    static let surface  = Color.white            // cards / bars
    static let text     = Color(hex: 0x1B2229)
    static let muted    = Color(hex: 0x6B7581)
    static let border   = Color(hex: 0xE8ECF0)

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
            .shadow(color: Color(hex: 0x04080E, alpha: 0.55), radius: 13, x: 0, y: 10)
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
