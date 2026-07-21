import SwiftUI

// MARK: - Screen · 主页(完整暗色主页 + 螺旋选择器版块)
//
// The app's home — one fixed screen, all dark. It is *not* just the spiral anymore: the spiral is now a
// single section sitting in the middle ~55–60% of the height, wrapped in a proper page:
//
//   · nav        — glowing orb + 对帧 wordmark + avatar dot (kept clear of the status bar)
//   · title      — small eyebrow「选一支来跳」+ big「今天想练哪支?」
//   · spiral     — the 3D deck of 12 dance covers, unchanged interaction (drag to rotate, tap to front,
//                  front card highlighted). Horizontal drag only; the page itself never scrolls.
//   · CTA        — the centered card's name + a white pill「选『XXX』来跳 →」+ a secondary upload link
//   · tab bar    — 选舞 / 进度 / 我的 (选舞 active) — placeholders
//
// Behind everything is a restrained dark "atmosphere": a few slow, dim, blurred frame-streams + soft
// colour glows, borrowed from the promo page but slowed right down so it never fights the cards or text.
//
// The whole screen owns its own dark palette (RootView locks .home to `.dark`).

// MARK: - Local palette

private enum Home {
    static let ink   = Color(hex: 0xF3F5FA)
    static let muted = Color(hex: 0x8A93A6)
    static let dim   = Color(hex: 0x565D6B)

    /// Cards on screen.
    static let count = 12
}

// MARK: - Covers
//
// 12 dance covers, names + gradients copied straight from the prototype's `COVERS` array. No real
// artwork yet — each cover is a distinct gradient. Real thumbnails land when the content library does.

private enum CoverFill {
    case linear(Double, [UInt])                 // angle°, evenly-spaced hex stops
    case linearStops(Double, [(UInt, Double)])  // angle°, (hex, location 0…1)
    case radial(UnitPoint, [UInt])              // center, hex stops
}

private struct DanceCover: Identifiable {
    let id: Int
    let name: String
    let fill: CoverFill
}

private let covers: [DanceCover] = [
    .init(id: 0,  name: "APT.",       fill: .linear(145, [0xFF5A5F, 0xFFB36B])),
    .init(id: 1,  name: "Magnetic",   fill: .linear(160, [0x7B6BFF, 0x20E3D2])),
    .init(id: 2,  name: "Supernova",  fill: .radial(UnitPoint(x: 0.30, y: 0.15), [0xFF8A5B, 0x3A1C71])),
    .init(id: 3,  name: "Whiplash",   fill: .linearStops(150, [(0x12C2E9, 0), (0xC471ED, 0.55), (0xF64F59, 1)])),
    .init(id: 4,  name: "SPOT!",      fill: .linear(160, [0xF9D423, 0xFF4E50])),
    .init(id: 5,  name: "Drama",      fill: .linearStops(150, [(0x0F2027, 0), (0x2C5364, 0.55), (0x00D2FF, 1)])),
    .init(id: 6,  name: "Smart",      fill: .linear(160, [0xEE9CA7, 0xFFDDE1])),
    .init(id: 7,  name: "Armageddon", fill: .radial(UnitPoint(x: 0.70, y: 0.10), [0x8E2DE2, 0x4A00E0])),
    .init(id: 8,  name: "How Sweet",  fill: .linearStops(150, [(0xFFD1FF, 0), (0xFAD0C4, 0.5), (0xA1C4FD, 1)])),
    .init(id: 9,  name: "Sticky",     fill: .linear(160, [0xF857A6, 0xFF5858])),
    .init(id: 10, name: "Love 119",   fill: .linear(150, [0x43CEA2, 0x185A9D])),
    .init(id: 11, name: "Sugar Rush", fill: .linear(160, [0xFF9A9E, 0xA18CD1])),
]

// MARK: - HomeView

struct HomeView: View {
    /// Fired when the user commits to a dance ("选『XXX』来跳 →"). Carries the chosen dance name so the
    /// flow can treat it as the "standard source".
    var onPick: (String) -> Void

    /// Fired by the secondary link「传我自己的标准视频」— enter the flow with no preset dance.
    var onUploadOwn: () -> Void = {}

    /// Logical spiral position. `position` == which card index sits dead-center (front). Not wrapped
    /// while animating, so eased moves never jump across the seam; layout folds it mod N.
    @State private var position: Double = -2.0   // starts wound back; springs to 0 on appear
    @State private var deckOpacity: Double = 0
    @State private var hasInteracted = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var n: Int { Home.count }

    /// The centered card index (the one the CTA names + highlights).
    private var frontIndex: Int {
        let r = Int(position.rounded())
        return ((r % n) + n) % n
    }

    var body: some View {
        VStack(spacing: 0) {
            titleBlock

            // The spiral is just one section now — it flexes to fill the middle of the page
            // (~55–60% of the height between the nav and the CTA).
            SpiralDeck(position: $position,
                       hasInteracted: $hasInteracted,
                       deckOpacity: deckOpacity,
                       frontIndex: frontIndex,
                       reduceMotion: reduceMotion)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            ctaBlock
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .top, spacing: 0) { navBar }
        .safeAreaInset(edge: .bottom, spacing: 0) { tabBar }
        .background { AmbientBackdrop(reduceMotion: reduceMotion).ignoresSafeArea() }
        .background(Color.black.ignoresSafeArea())
        .onAppear(perform: animateIn)
    }

    // MARK: Nav (kept clear of the status bar via .safeAreaInset)

    private var navBar: some View {
        HStack(spacing: 11) {
            Orb()
            Text("对帧")
                .font(.rounded(19, .bold))
                .foregroundStyle(Home.ink)
                .tracking(1)
            Spacer()
            // Avatar dot.
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0x2A2F6B), Color(hex: 0x0B0D12)],
                                     center: UnitPoint(x: 0.5, y: 0.35), startRadius: 0, endRadius: 18))
                .frame(width: 30, height: 30)
                .overlay(Circle().stroke(.white.opacity(0.16), lineWidth: 1))
                .overlay(Image(systemName: "person.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Home.muted))
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: Title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("选一支来跳")
                .font(.readout(11))
                .tracking(3)
                .foregroundStyle(Home.muted)
            Text("今天想练哪支?")
                .font(.rounded(30, .bold))
                .foregroundStyle(Home.ink)
            Text("横向拖动旋转 · 点卡片选中")
                .font(.readout(11))
                .tracking(0.5)
                .foregroundStyle(Home.dim)
                .opacity(hasInteracted ? 0 : 1)
                .animation(.easeOut(duration: 0.4), value: hasInteracted)
                .padding(.top, 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 6)
    }

    // MARK: Bottom CTA

    private var ctaBlock: some View {
        VStack(spacing: 12) {
            HStack(spacing: 7) {
                Text("当前选中")
                    .font(.readout(10))
                    .tracking(2)
                    .foregroundStyle(Home.dim)
                Text(covers[frontIndex].name)
                    .font(.rounded(15, .semibold))
                    .foregroundStyle(Home.ink)
                    .animation(.easeInOut(duration: 0.18), value: frontIndex)
            }

            Button {
                onPick(covers[frontIndex].name)
            } label: {
                HStack(spacing: 6) {
                    Text("选").font(.rounded(16, .semibold))
                    Text("『\(covers[frontIndex].name)』").font(.rounded(16, .heavy))
                    Text("来跳 →").font(.rounded(16, .semibold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 26)
                .padding(.vertical, 15)
                .background(Capsule().fill(.white))
                .shadow(color: Color(hex: 0x8FA6E6, alpha: 0.28), radius: 18, y: 8)
                .animation(.easeInOut(duration: 0.18), value: frontIndex)
            }
            .buttonStyle(.plain)

            Button(action: onUploadOwn) {
                Text("或 · 传我自己的标准视频")
                    .font(.system(size: 13))
                    .foregroundStyle(Home.muted)
                    .underline(false)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    // MARK: Tab bar (placeholder — 选舞 active)

    private var tabBar: some View {
        HStack(spacing: 0) {
            TabItem(title: "选舞", icon: "square.stack.3d.up.fill", active: true)
            TabItem(title: "进度", icon: "chart.bar.fill",         active: false)
            TabItem(title: "我的", icon: "person.fill",            active: false)
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.06)).frame(height: 1)
        }
    }

    // MARK: Interaction

    private func animateIn() {
        if reduceMotion {
            position = 0
            deckOpacity = 1
            return
        }
        withAnimation(.easeOut(duration: 0.95)) {
            position = 0
            deckOpacity = 1
        }
    }
}

// MARK: - Tab item

private struct TabItem: View {
    let title: String
    let icon: String
    let active: Bool

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: active ? .semibold : .regular))
            Text(title)
                .font(.system(size: 10.5, weight: active ? .semibold : .regular))
        }
        .foregroundStyle(active ? Home.ink : Home.dim)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - SpiralDeck
//
// The spiral section. Owns the drag gesture and tap-to-front, mutating the shared `position`. The math
// is 1:1 with the verified prototype (see `CardMetrics`) — only the *region* it lays out in shrank from
// the full screen to this section, so `geo.size` here is the section, not the screen.

private struct SpiralDeck: View {
    @Binding var position: Double
    @Binding var hasInteracted: Bool
    let deckOpacity: Double
    let frontIndex: Int
    let reduceMotion: Bool

    @State private var dragBase: Double? = nil

    private var n: Int { Home.count }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let S = min(W, H)
            let cardW = max(120, min(S * 0.30, 220))
            let cardH = cardW * 1.4
            let R = S * 0.5
            let focal = S * 1.25
            let yStep = H * 0.135
            let stepPx = cardW * 1.05
            let originX = W * 0.5
            let originY = H * 0.5

            ZStack {
                ForEach(covers) { cover in
                    let m = CardMetrics(index: cover.id, position: position,
                                        n: n, R: R, focal: focal, yStep: yStep)
                    CoverCard(cover: cover, cardW: cardW, cardH: cardH,
                              isFront: cover.id == frontIndex, brightness: m.norm)
                        .rotation3DEffect(.degrees(-m.ang * 26), axis: (x: 0, y: 1, z: 0))
                        .scaleEffect(m.scale)
                        .blur(radius: (1 - m.norm) * 1.4)
                        .opacity(m.opacity)
                        .position(x: originX + m.sx * m.scale, y: originY + m.sy * m.scale)
                        .zIndex(m.z)
                        .onTapGesture { bringToFront(cover.id) }
                }
            }
            .frame(width: W, height: H)
            .opacity(deckOpacity)
            .contentShape(Rectangle())
            .gesture(dragGesture(stepPx: stepPx))
        }
    }

    private func dragGesture(stepPx: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                if dragBase == nil {
                    dragBase = position
                    if !hasInteracted { hasInteracted = true }
                }
                position = dragBase! - Double(value.translation.width / stepPx)
            }
            .onEnded { value in
                let base = dragBase ?? position
                // Inertial glide toward the predicted end, mirroring the prototype's vel decay.
                let target = base - Double(value.predictedEndTranslation.width / stepPx)
                dragBase = nil
                withAnimation(.easeOut(duration: 0.55)) { position = target }
            }
    }

    /// Animate the tapped card to dead-center along the shortest path (never crossing the seam).
    private func bringToFront(_ i: Int) {
        if !hasInteracted { hasInteracted = true }
        var delta = (Double(i) - position).truncatingRemainder(dividingBy: Double(n))
        if delta > Double(n) / 2 { delta -= Double(n) }
        if delta < -Double(n) / 2 { delta += Double(n) }
        withAnimation(.easeInOut(duration: 0.5)) { position += delta }
    }
}

// MARK: - Spiral math (1:1 with the prototype's layout())

private struct CardMetrics {
    let ang: Double
    let z: Double
    let sx: Double
    let sy: Double
    let scale: Double
    let opacity: Double
    let norm: Double   // 0 (far/back) … 1 (front)

    init(index i: Int, position p: Double, n: Int, R: CGFloat, focal: CGFloat, yStep: CGFloat) {
        let N = Double(n)
        var rel = (Double(i) - p).truncatingRemainder(dividingBy: N)
        rel = (rel + N).truncatingRemainder(dividingBy: N)
        if rel > N / 2 { rel -= N }

        let ANG = 0.6
        let a = rel * ANG
        let r = Double(R)
        let f = Double(focal)
        let zz = r * cos(a)
        let xx = r * sin(a)
        let yy = rel * Double(yStep)
        let sc = f / (f - zz)

        ang = a
        z = zz
        sx = xx
        sy = yy
        scale = sc
        norm = (zz + r) / (2 * r)
        opacity = max(0, 1 - pow(abs(rel) / (N / 2), 1.5))
    }
}

// MARK: - Cover card

private struct CoverCard: View {
    let cover: DanceCover
    let cardW: CGFloat
    let cardH: CGFloat
    let isFront: Bool
    let brightness: Double   // norm: dims far cards toward black

    var body: some View {
        ZStack {
            // Cover gradient.
            Rectangle().fill(coverStyle(cover.fill, radius: cardH))

            // Glass sheen.
            LinearGradient(stops: [.init(color: .white.opacity(0.28), location: 0),
                                   .init(color: .clear, location: 0.42)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.22), .clear],
                           center: UnitPoint(x: 0.5, y: 0.08), startRadius: 0, endRadius: cardW * 0.75)

            // Bottom scrim.
            LinearGradient(stops: [.init(color: .clear, location: 0.54),
                                   .init(color: .black.opacity(0.72), location: 1)],
                           startPoint: .top, endPoint: .bottom)

            // Distance darkening (CSS brightness() → black overlay).
            Color.black.opacity(0.5 * (1 - brightness))

            // Text + chips.
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer()
                    Text("0:20")
                        .font(.readout(8.5))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.4)))
                }
                Spacer()
                Text(cover.name)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("抖音热舞")
                    .font(.readout(8.5))
                    .tracking(0.8)
                    .foregroundStyle(Color(hex: 0xE8ECF4).opacity(0.82))
                    .padding(.top, 3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
        }
        .frame(width: cardW, height: cardH)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isFront ? Color.white.opacity(0.55) : Color.white.opacity(0.14),
                        lineWidth: isFront ? 1.5 : 1)
        )
        .shadow(color: isFront ? Color(hex: 0x7896DC, alpha: 0.55) : Color.black.opacity(0.7),
                radius: isFront ? 26 : 20, x: 0, y: isFront ? 18 : 16)
    }
}

// MARK: - Gradient helpers

private func coverStyle(_ f: CoverFill, radius: CGFloat) -> AnyShapeStyle {
    switch f {
    case .linear(let deg, let hexes):
        let (s, e) = linePoints(deg)
        return AnyShapeStyle(LinearGradient(gradient: Gradient(colors: hexes.map { Color(hex: $0) }),
                                            startPoint: s, endPoint: e))
    case .linearStops(let deg, let stops):
        let (s, e) = linePoints(deg)
        let g = Gradient(stops: stops.map { .init(color: Color(hex: $0.0), location: $0.1) })
        return AnyShapeStyle(LinearGradient(gradient: g, startPoint: s, endPoint: e))
    case .radial(let center, let hexes):
        return AnyShapeStyle(RadialGradient(gradient: Gradient(colors: hexes.map { Color(hex: $0) }),
                                            center: center, startRadius: 0, endRadius: radius))
    }
}

/// CSS `linear-gradient(<deg>, …)` → SwiftUI start/end UnitPoints. 0° points up, clockwise.
private func linePoints(_ deg: Double) -> (UnitPoint, UnitPoint) {
    let a = deg * .pi / 180
    let dx = sin(a)
    let dy = -cos(a)
    return (UnitPoint(x: 0.5 - dx / 2, y: 0.5 - dy / 2),
            UnitPoint(x: 0.5 + dx / 2, y: 0.5 + dy / 2))
}

// MARK: - Ambient backdrop
//
// The dark "atmosphere" behind the whole page. Borrows the promo page's frame-stream + soft-glow motif,
// but deliberately restrained: the streams are slow, dim and heavily blurred, the glows are large and
// faint, and a vignette keeps the centre dark so the cards and text stay legible. Motion freezes under
// Reduce Motion.

private struct AmbientBackdrop: View {
    let reduceMotion: Bool

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            ZStack {
                Color.black

                // Faint, static colour glows pooling in the corners.
                SoftGlows(width: W, height: H)

                // Slow, dim, blurred frame-stream — the promo motif, turned right down.
                FrameStream(reduceMotion: reduceMotion)
                    .blur(radius: 22)
                    .opacity(0.55)
                    .blendMode(.plusLighter)

                // Faint grid, masked so it fades toward the edges.
                Canvas { ctx, size in
                    let step: CGFloat = 64
                    var path = Path()
                    var x: CGFloat = 0
                    while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                    var y: CGFloat = 0
                    while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                    ctx.stroke(path, with: .color(.white.opacity(0.03)), lineWidth: 1)
                }
                .mask(
                    RadialGradient(stops: [.init(color: .black, location: 0.30),
                                           .init(color: .clear, location: 0.85)],
                                   center: UnitPoint(x: 0.5, y: 0.45),
                                   startRadius: 0, endRadius: max(W, H) * 0.7)
                )

                // Vignette: darkens the corners, keeps the centre readable.
                RadialGradient(stops: [.init(color: .clear, location: 0.50),
                                       .init(color: .black.opacity(0.72), location: 1)],
                               center: UnitPoint(x: 0.5, y: 0.42),
                               startRadius: 0, endRadius: max(W, H) * 0.85)
            }
        }
    }
}

/// A few large, faint, static radial glows — the "soft light" pooling behind the page.
private struct SoftGlows: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            glow(Color(hex: 0x37C9A0), x: 0.14, y: 0.16, r: width * 0.95, op: 0.13)  // mint, top-left
            glow(Color(hex: 0x7B6BFF), x: 0.92, y: 0.30, r: width * 0.95, op: 0.13)  // violet, right
            glow(Color(hex: 0xFF6E85), x: 0.55, y: 1.02, r: width * 1.15, op: 0.11)  // coral, bottom
        }
        .blur(radius: 40)
    }

    private func glow(_ color: Color, x: CGFloat, y: CGFloat, r: CGFloat, op: Double) -> some View {
        RadialGradient(colors: [color.opacity(op), .clear],
                       center: UnitPoint(x: x, y: y), startRadius: 0, endRadius: r)
    }
}

/// The frame-stream: soft vertical "frame" panels drifting toward the viewer in perspective. Same idea
/// as the promo page's canvas, but ~1/3 the speed and drawn as soft glass so it reads as slow light.
private struct FrameStream: View {
    let reduceMotion: Bool

    // Fixed lanes: x offset (fraction of width from centre), highlight + mid colours.
    private static let lanes: [(x: CGFloat, hi: Color, mid: Color)] = [
        (-0.34,  Color(hex: 0xD2FAF0), Color(hex: 0x5ADCC3)),  // mint
        (-0.20,  Color(hex: 0xDED8FF), Color(hex: 0x9682F5)),  // violet
        (-0.075, Color(hex: 0xFFD6CC), Color(hex: 0xFF768A)),  // coral
        (0.075,  Color(hex: 0xFFECE2), Color(hex: 0xFFB6A0)),  // peach
        (0.20,   Color(hex: 0xD2EBFF), Color(hex: 0x6CB4F5)),  // sky
        (0.34,   Color(hex: 0xCAD8FF), Color(hex: 0x5C78F0)),  // blue
    ]
    private static let per = 2   // panels per lane

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                draw(ctx, size, tl.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, _ time: Double) {
        let W = size.width, H = size.height
        guard W > 1, H > 1 else { return }
        let focal = max(W * 0.6, 520)
        let near = focal * 0.2
        let far  = focal * 2.9
        let vpY  = H * 0.34
        let Wp   = W * 0.075
        let Hp   = W * 0.62
        let cycle = 46.0   // seconds for one panel to travel far → near (very slow)

        for (li, lane) in Self.lanes.enumerated() {
            for i in 0..<Self.per {
                // Phase 0→1 over `cycle`, staggered per lane / index. Deterministic from time (no state).
                let phase = ((time / cycle) + Double(li) * 0.13 + Double(i) / Double(Self.per))
                    .truncatingRemainder(dividingBy: 1)
                let z = far - CGFloat(phase) * (far - near)
                let s = focal / z
                let sx = W * 0.5 + lane.x * W * s
                let w = Wp * s
                let h = Hp * s
                let topY = vpY + Hp * 0.04 * s
                if w < 0.5 || topY > H { continue }

                // Dim at both ends of the run, brightest in the middle (mirrors the promo fade curve).
                let depth = (z - near) / (far - near)   // 1 far … 0 near
                let fade = min(1, (1 - depth) * 1.2 + 0.22) * min(1, depth * 8 + 0.05)
                let a = Double(fade) * 0.5

                let rect = CGRect(x: sx - w / 2, y: topY, width: w, height: h)
                let g = Gradient(stops: [
                    .init(color: lane.hi.opacity(a * 0.9),  location: 0),
                    .init(color: lane.mid.opacity(a * 0.7), location: 0.42),
                    .init(color: lane.mid.opacity(0),       location: 1),
                ])
                let path = Path(roundedRect: rect, cornerRadius: max(2, w * 0.22))
                ctx.fill(path, with: .linearGradient(
                    g,
                    startPoint: CGPoint(x: rect.midX, y: rect.minY),
                    endPoint:   CGPoint(x: rect.midX, y: rect.maxY)))
            }
        }
    }
}

private struct Orb: View {
    var body: some View {
        Circle()
            .fill(
                RadialGradient(stops: [.init(color: Color(hex: 0xD6FFE9), location: 0),
                                       .init(color: Color(hex: 0x37C9A0), location: 0.32),
                                       .init(color: Color(hex: 0x2A2F6B), location: 0.78)],
                               center: UnitPoint(x: 0.34, y: 0.30), startRadius: 0, endRadius: 26)
            )
            .frame(width: 30, height: 30)
            .shadow(color: Color(hex: 0x37C9A0, alpha: 0.5), radius: 10, y: 6)
    }
}

#Preview("主页 · 完整暗色主页") {
    HomeView(onPick: { _ in })
        .preferredColorScheme(.dark)
}
