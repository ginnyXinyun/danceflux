import SwiftUI
import QuartzCore

// MARK: - Screen · 主页(明亮统一版 + 螺旋选择器版块)
//
// The app's home — one bright screen. The spiral is one section sitting in the middle of a proper page:
//
//   · nav        — glowing orb + Danceflux wordmark + avatar dot (kept clear of the status bar)
//   · title      — small eyebrow「选一支来跳」+ big「今天想练哪支?」
//   · spiral     — the 3D deck of 12 dance covers (drag to rotate, tap to front, front card highlighted).
//   · CTA        — the centered card's name + a dark pill「选『XXX』来跳 →」+ a secondary upload link
//   · tab bar    — 选舞 / 进度 / 我的 (选舞 active) — placeholders
//
// Behind everything is the shared bright `LightAmbience`.
//
// SPIRAL DRIVE (why CADisplayLink, not withAnimation):
// The spiral is an *open* helix — each card's `rel` folds at the far back (the loop seam), where x flips
// left/right and y jumps top↔bottom. The prototype hides that instant fold behind opacity≈0 because it
// redraws every frame with no interpolation. SwiftUI's `withAnimation` instead interpolates a modifier
// from its *start* value to its *end* value, so a folding card gets animated as a 0.5s diagonal *fly*
// across the screen at the seam. Fix: drive `position` continuously from a CADisplayLink (a rAF clone).
// Transforms then follow `position` every frame with no implicit interpolation, so the fold is an
// invisible one-frame jump at opacity≈0 again — smooth through the loop, drag / glide / snap alike.

// MARK: - Local palette

private enum Home {
    static let ink   = Palette.text
    static let muted = Palette.muted
    static let dim   = Color(hex: 0xAAB2BE)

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

// MARK: - Spiral motion driver
//
// Owns `position` and advances it every display frame (drag → direct, glide/snap/intro → exponential
// approach toward a target). Because the deck reads `position` each frame with no `withAnimation`, the
// helix fold at the loop seam stays an invisible one-frame jump instead of an interpolated fly-across.

private final class SpiralMotion: NSObject, ObservableObject {
    @Published private(set) var position: Double

    var reduceMotion = false

    private let n: Int
    private var target: Double? = nil
    private var dragging = false
    private var dragBase: Double = 0

    private var link: CADisplayLink?
    private var lastT: CFTimeInterval = 0

    init(n: Int, start: Double) {
        self.n = n
        self.position = start
        super.init()
    }

    func begin() {
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.add(to: .main, forMode: .common)
        link = l
        lastT = CACurrentMediaTime()
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    var isDragging: Bool { dragging }

    /// Ease to an absolute position (intro, snap-to-card, glide end).
    func ease(to p: Double) {
        if reduceMotion { position = p; target = nil; return }
        target = p
    }

    func beginDrag() {
        dragging = true
        target = nil
        dragBase = position
    }

    func drag(translationX: Double, stepPx: CGFloat) {
        guard stepPx > 0 else { return }
        position = dragBase - Double(translationX) / Double(stepPx)
    }

    func endDrag(predictedTranslationX: Double, stepPx: CGFloat) {
        dragging = false
        guard stepPx > 0 else { return }
        // `predictedEndTranslation` already carries the flick's inertia; glide there smoothly.
        ease(to: dragBase - Double(predictedTranslationX) / Double(stepPx))
    }

    /// Snap card `i` to dead-centre along the shortest path. `position` stays a continuous stream, so the
    /// seam fold (if the path crosses it) happens hidden in the far back, never as a visible jump.
    func snap(toIndex i: Int) {
        var delta = (Double(i) - position).truncatingRemainder(dividingBy: Double(n))
        if delta >  Double(n) / 2 { delta -= Double(n) }
        if delta < -Double(n) / 2 { delta += Double(n) }
        ease(to: position + delta)
    }

    @objc private func step(_ link: CADisplayLink) {
        let now = link.timestamp
        var dt = now - lastT
        lastT = now
        if dt <= 0 { return }
        dt = min(dt, 0.05)

        guard !dragging else { return }   // the finger drives `position` directly
        guard let t = target else { return }   // idle: don't touch/publish `position`

        position += (t - position) * min(1, dt * 6.0)
        if abs(t - position) < 0.0015 {
            position = t
            target = nil
        }
    }
}

// MARK: - HomeView

struct HomeView: View {
    /// Fired when the user commits to a dance ("选『XXX』来跳 →"). Carries the chosen dance name so the
    /// flow can treat it as the "standard source".
    var onPick: (String) -> Void

    /// Fired by the secondary link「传我自己的标准视频」— enter the flow with no preset dance.
    var onUploadOwn: () -> Void = {}

    @StateObject private var motion = SpiralMotion(n: Home.count, start: -2.0)
    @State private var deckOpacity: Double = 0
    @State private var hasInteracted = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var n: Int { Home.count }

    /// The centered card index (the one the CTA names + highlights).
    private var frontIndex: Int {
        let r = Int(motion.position.rounded())
        return ((r % n) + n) % n
    }

    var body: some View {
        VStack(spacing: 0) {
            titleBlock

            // The spiral is just one section now — it flexes to fill the middle of the page
            // (~55–60% of the height between the nav and the CTA).
            SpiralDeck(motion: motion,
                       hasInteracted: $hasInteracted,
                       deckOpacity: deckOpacity,
                       frontIndex: frontIndex)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            ctaBlock
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .top, spacing: 0) { navBar }
        .safeAreaInset(edge: .bottom, spacing: 0) { tabBar }
        .background { LightAmbience(motion: true, reduceMotion: reduceMotion) }
        .background(Palette.bg.ignoresSafeArea())
        .onAppear {
            motion.reduceMotion = reduceMotion
            motion.begin()
            motion.ease(to: 0)                 // spring from the wound-back start
            if reduceMotion {
                deckOpacity = 1
            } else {
                withAnimation(.easeOut(duration: 0.6)) { deckOpacity = 1 }
            }
        }
        .onDisappear { motion.stop() }
    }

    // MARK: Nav (kept clear of the status bar via .safeAreaInset)

    private var navBar: some View {
        HStack(spacing: 11) {
            Orb()
            Text("Danceflux")
                .font(.rounded(19, .bold))
                .foregroundStyle(Home.ink)
                .tracking(1)
            Spacer()
            // Avatar dot.
            Circle()
                .fill(Palette.surface)
                .frame(width: 30, height: 30)
                .overlay(Circle().stroke(Palette.border, lineWidth: 1))
                .overlay(Image(systemName: "person.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Home.muted))
                .shadow(color: Palette.cardShadow, radius: 6, y: 3)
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
                .foregroundStyle(.white)
                .padding(.horizontal, 26)
                .padding(.vertical, 15)
                .background(Capsule().fill(Palette.text))
                .shadow(color: Palette.you.opacity(0.28), radius: 16, y: 8)
                .animation(.easeInOut(duration: 0.18), value: frontIndex)
            }
            .buttonStyle(.plain)

            Button(action: onUploadOwn) {
                Text("或 · 传我自己的标准视频")
                    .font(.system(size: 13))
                    .foregroundStyle(Home.muted)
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
        .background(Palette.bg.opacity(0.85))
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.border).frame(height: 1)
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
        .foregroundStyle(active ? Palette.you : Home.dim)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - SpiralDeck
//
// The spiral section. Reads `motion.position` each frame and lays the deck out with `CardMetrics` (math
// 1:1 with the verified prototype). Drag / tap talk to `motion`; the display link does the advancing.

private struct SpiralDeck: View {
    @ObservedObject var motion: SpiralMotion
    @Binding var hasInteracted: Bool
    let deckOpacity: Double
    let frontIndex: Int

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
                    let m = CardMetrics(index: cover.id, position: motion.position,
                                        n: n, R: R, focal: focal, yStep: yStep)
                    CoverCard(cover: cover, cardW: cardW, cardH: cardH,
                              isFront: cover.id == frontIndex, brightness: m.norm)
                        .rotation3DEffect(.degrees(-m.ang * 26), axis: (x: 0, y: 1, z: 0))
                        .scaleEffect(m.scale)
                        .blur(radius: (1 - m.norm) * 1.4)
                        .opacity(m.opacity)
                        .position(x: originX + m.sx * m.scale, y: originY + m.sy * m.scale)
                        .zIndex(m.z)
                        .onTapGesture {
                            if !hasInteracted { hasInteracted = true }
                            motion.snap(toIndex: cover.id)
                        }
                }
            }
            .frame(width: W, height: H)
            .opacity(deckOpacity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        if !motion.isDragging {
                            motion.beginDrag()
                            if !hasInteracted { hasInteracted = true }
                        }
                        motion.drag(translationX: value.translation.width, stepPx: stepPx)
                    }
                    .onEnded { value in
                        motion.endDrag(predictedTranslationX: value.predictedEndTranslation.width,
                                       stepPx: stepPx)
                    }
            )
        }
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
    let brightness: Double   // norm: fogs far cards toward the paper instead of toward black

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

            // Bottom scrim (keeps the white name legible on any cover).
            LinearGradient(stops: [.init(color: .clear, location: 0.54),
                                   .init(color: .black.opacity(0.72), location: 1)],
                           startPoint: .top, endPoint: .bottom)

            // Distance fog: far cards dissolve into the bright paper, not into black.
            Palette.bg.opacity(0.62 * (1 - brightness))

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
                    .foregroundStyle(Color(hex: 0xF3F5FA).opacity(0.9))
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
                .stroke(isFront ? Color.white.opacity(0.85) : Color.white.opacity(0.28),
                        lineWidth: isFront ? 2 : 1)
        )
        // Depth via soft cool-tinted shadow: the front card sits highest.
        .shadow(color: Color(hex: 0x1B2540, alpha: isFront ? 0.34 : 0.16),
                radius: isFront ? 30 : 16, x: 0, y: isFront ? 20 : 12)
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

// MARK: - Brand orb

private struct Orb: View {
    var body: some View {
        Circle()
            .fill(
                RadialGradient(stops: [.init(color: Color(hex: 0xD6FFE9), location: 0),
                                       .init(color: Color(hex: 0x37C9A0), location: 0.34),
                                       .init(color: Color(hex: 0x7E82F0), location: 0.92)],
                               center: UnitPoint(x: 0.34, y: 0.30), startRadius: 0, endRadius: 26)
            )
            .frame(width: 30, height: 30)
            .overlay(Circle().stroke(.white.opacity(0.65), lineWidth: 1))
            .shadow(color: Color(hex: 0x37C9A0, alpha: 0.4), radius: 9, y: 5)
    }
}

#Preview("主页 · 明亮统一") {
    HomeView(onPick: { _ in })
        .preferredColorScheme(.light)
}
