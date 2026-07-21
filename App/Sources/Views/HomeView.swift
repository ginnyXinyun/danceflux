import SwiftUI

// MARK: - Screen · 主页(螺旋热舞选择器)
//
// The app's home. A dark, deliberate "stage" — pure black + a faint grid + a vignette — with a
// rising 3D spiral of 12 dance covers. Drag to rotate, tap a card to bring it to the front, and the
// bottom CTA always names whichever card is dead-center. This is a 1:1 native port of the verified
// web prototype (reframe-spiral-picker.html): the spiral math in `CardMetrics` mirrors its `layout()`
// exactly (rel → ang → z/x/y → scale), only re-expressed as SwiftUI transforms.
//
// Unlike the rest of the app (a bright, `.light`-locked product), this screen owns its own dark
// palette so it reads the way it was designed regardless of the device theme.

// MARK: - Local palette (mirrors the prototype's :root vars)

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

    /// Logical spiral position. `position` == which card index sits dead-center (front). Not wrapped
    /// while animating, so eased moves never jump across the seam; layout folds it mod N.
    @State private var position: Double = -2.0   // starts wound back; springs to 0 on appear
    @State private var deckOpacity: Double = 0
    @State private var dragBase: Double? = nil
    @State private var hasInteracted = false
    @State private var listToast = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var n: Int { Home.count }

    /// The centered card index (the one the CTA names + highlights).
    private var frontIndex: Int {
        let r = Int(position.rounded())
        return ((r % n) + n) % n
    }

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width
            let H = geo.size.height
            let S = min(W, H)
            let cardW = max(128, min(S * 0.27, 236))
            let cardH = cardW * 1.4
            let R = S * 0.5
            let focal = S * 1.25
            let yStep = H * 0.135
            let stepPx = cardW * 1.05
            let originX = W * 0.5
            let originY = H * 0.46

            ZStack {
                // 1 — the dark stage.
                StageBackdrop(width: W, height: H)

                // 2 — the spiral deck.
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
                .opacity(deckOpacity)
                .contentShape(Rectangle())
                .gesture(dragGesture(stepPx: stepPx))

                // 3 — top chrome + help + CTA.
                overlayChrome
            }
            .frame(width: W, height: H)
        }
        .background(Color.black.ignoresSafeArea())
        .ignoresSafeArea()
        .onAppear(perform: animateIn)
    }

    // MARK: Overlay chrome

    private var overlayChrome: some View {
        VStack(spacing: 0) {
            // Top row: orb · (spiral · list) · brand.
            ZStack {
                HStack {
                    Orb()
                    Spacer()
                }
                Toggle119()   // decorative spiral/list switch
                HStack {
                    Spacer()
                    Text("对帧 · 选一支来跳")
                        .font(.readout(11))
                        .tracking(2)
                        .foregroundStyle(Home.muted)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)

            Text("拖动旋转 · 点卡片选中")
                .font(.readout(11))
                .tracking(1)
                .foregroundStyle(Home.dim)
                .opacity(hasInteracted ? 0 : 1)
                .padding(.top, 18)

            Spacer()

            // Bottom CTA.
            VStack(spacing: 12) {
                Text("当前选中")
                    .font(.readout(10))
                    .tracking(3)
                    .foregroundStyle(Home.muted)
                Button {
                    onPick(covers[frontIndex].name)
                } label: {
                    HStack(spacing: 8) {
                        Text("选").font(.system(size: 15, weight: .semibold))
                        Text(covers[frontIndex].name).font(.system(size: 15, weight: .heavy))
                        Text("来跳 →").font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(.white))
                    .animation(.easeInOut(duration: 0.18), value: frontIndex)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 42)
        }
        .overlay(alignment: .bottom) {
            if listToast {
                Text("列表视图 — 原型只做了螺旋视图")
                    .font(.system(size: 14))
                    .foregroundStyle(Color(hex: 0x8EF0DC))
                    .padding(.horizontal, 20).padding(.vertical, 12)
                    .background(Capsule().fill(Color(hex: 0x12B69C, alpha: 0.16)))
                    .overlay(Capsule().stroke(Color(hex: 0x12B69C, alpha: 0.5), lineWidth: 1))
                    .padding(.bottom, 42)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: Decorative spiral/list toggle

    @ViewBuilder private func Toggle119() -> some View {
        HStack(spacing: 10) {
            Text("spiral").foregroundStyle(Home.ink)
            Circle().fill(Home.dim).frame(width: 5, height: 5)
            Text("list")
                .foregroundStyle(Home.dim)
                .onTapGesture {
                    withAnimation(.easeOut(duration: 0.25)) { listToast = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                        withAnimation(.easeIn(duration: 0.3)) { listToast = false }
                    }
                }
        }
        .font(.readout(13))
        .tracking(0.5)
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

    private func dragGesture(stepPx: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                if dragBase == nil {
                    dragBase = position
                    if !hasInteracted { withAnimation { hasInteracted = true } }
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
        if !hasInteracted { withAnimation { hasInteracted = true } }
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

// MARK: - Backdrop pieces

private struct StageBackdrop: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            Color.black

            // Faint grid, masked so it fades toward the edges.
            Canvas { ctx, size in
                let step: CGFloat = 64
                var path = Path()
                var x: CGFloat = 0
                while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                var y: CGFloat = 0
                while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                ctx.stroke(path, with: .color(.white.opacity(0.035)), lineWidth: 1)
            }
            .mask(
                RadialGradient(stops: [.init(color: .black, location: 0.30),
                                       .init(color: .clear, location: 0.85)],
                               center: UnitPoint(x: 0.5, y: 0.45),
                               startRadius: 0, endRadius: max(width, height) * 0.7)
            )

            // Vignette: darkens the corners.
            RadialGradient(stops: [.init(color: .clear, location: 0.55),
                                   .init(color: .black.opacity(0.7), location: 1)],
                           center: UnitPoint(x: 0.5, y: 0.4),
                           startRadius: 0, endRadius: max(width, height) * 0.85)
        }
        .ignoresSafeArea()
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
            .frame(width: 34, height: 34)
            .shadow(color: Color(hex: 0x37C9A0, alpha: 0.5), radius: 10, y: 6)
    }
}

#Preview("主页 · 螺旋选择器") {
    HomeView(onPick: { _ in })
        .preferredColorScheme(.dark)
}
