import SwiftUI
import DancefluxCore

// MARK: - Freeze-frame comparison (the core of screen ②)
//
// Draws the standard skeleton (青绿 ghost) under your frozen skeleton (玫红, solid), then an orange
// dashed arrow from your problem joint to where the reference wants it. The gap *is* the thing to
// fix — no score, just "move this, to here".

struct SkeletonComparison: View {
    let you: PoseFrame
    let standard: PoseFrame
    let highlight: JointName
    var showStandard: Bool = true
    var showYou: Bool = true

    var body: some View {
        Canvas { ctx, size in
            // Keep the figure inside a padded, portrait-ish box centered in the stage.
            let inset: CGFloat = 26
            let boxW = min(size.width - inset * 2, (size.height - inset * 2) * 0.62)
            let rect = CGRect(
                x: (size.width - boxW) / 2,
                y: inset,
                width: boxW,
                height: size.height - inset * 2
            )

            if showStandard {
                drawPose(standard, in: rect, ctx: ctx,
                         color: Palette.std, lineWidth: 3.4, opacity: 0.72, headRadius: 9)
            }
            if showYou {
                drawPose(you, in: rect, ctx: ctx,
                         color: Palette.you, lineWidth: 4.0, opacity: 1.0, headRadius: 10)
            }
            if showStandard, showYou {
                drawFixArrow(in: rect, ctx: ctx)
            }
        }
    }

    // MARK: Skeleton

    private func drawPose(
        _ pose: PoseFrame, in rect: CGRect, ctx: GraphicsContext,
        color: Color, lineWidth: CGFloat, opacity: Double, headRadius: CGFloat
    ) {
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        for (a, b) in Skeleton.bones {
            // Skip the neck→nose stub; the head is drawn as a circle instead.
            if a == .nose || b == .nose { continue }
            guard let pa = pose.joints[a], let pb = pose.joints[b] else { continue }
            var path = Path()
            path.move(to: Skeleton.project(pa, in: rect))
            path.addLine(to: Skeleton.project(pb, in: rect))
            ctx.stroke(path, with: .color(color.opacity(opacity)), style: style)
        }
        // Head.
        if let nose = pose.joints[.nose] {
            let c = Skeleton.project(nose, in: rect)
            let r = headRadius
            ctx.fill(
                Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                with: .color(color.opacity(opacity))
            )
        }
    }

    // MARK: "Move it → here" arrow

    private func drawFixArrow(in rect: CGRect, ctx: GraphicsContext) {
        guard let yj = you.joints[highlight], let sj = standard.joints[highlight] else { return }
        let from = Skeleton.project(yj, in: rect)   // where you are
        let to   = Skeleton.project(sj, in: rect)   // where it should be

        // Ring around your problem joint.
        let ringR: CGFloat = 11
        ctx.stroke(
            Path(ellipseIn: CGRect(x: from.x - ringR, y: from.y - ringR, width: ringR * 2, height: ringR * 2)),
            with: .color(Palette.warn),
            style: StrokeStyle(lineWidth: 2)
        )

        // Dashed shaft, stopping a touch short of the arrowhead.
        let v = CGVector(dx: to.x - from.x, dy: to.y - from.y)
        let len = max(1, hypot(v.dx, v.dy))
        let ux = v.dx / len, uy = v.dy / len
        let shaftEnd = CGPoint(x: to.x - ux * 9, y: to.y - uy * 9)
        var shaft = Path()
        shaft.move(to: CGPoint(x: from.x + ux * ringR, y: from.y + uy * ringR))
        shaft.addLine(to: shaftEnd)
        ctx.stroke(shaft, with: .color(Palette.warn),
                   style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [4, 4]))

        // Filled arrowhead at the target.
        let wing: CGFloat = 6
        let nx = -uy, ny = ux // perpendicular
        var head = Path()
        head.move(to: to)
        head.addLine(to: CGPoint(x: to.x - ux * 11 + nx * wing, y: to.y - uy * 11 + ny * wing))
        head.addLine(to: CGPoint(x: to.x - ux * 11 - nx * wing, y: to.y - uy * 11 - ny * wing))
        head.closeSubpath()
        ctx.fill(head, with: .color(Palette.warn))
    }
}

// MARK: - Tiny abstract mark for the list thumbnails

/// A minimal two-stroke glyph (你 rose + 标准 teal) around the problem joint — echoes the little
/// SVG thumbnails in the spec's Top-5 cards.
struct ThumbMark: View {
    let problem: MockProblem

    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(x: 6, y: 6, width: size.width - 12, height: size.height - 12)
            stroke(problem.youPose, in: rect, ctx: ctx, color: Palette.you)
            stroke(problem.stdPose, in: rect, ctx: ctx, color: Palette.std)
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    RadialGradient(colors: [Palette.stage2, Palette.stage],
                                   center: UnitPoint(x: 0.5, y: 0.2), startRadius: 1, endRadius: 44)
                )
        )
        .frame(width: 44, height: 44)
    }

    /// Draw just the two bones adjacent to the highlight joint — enough to read as a little gesture.
    private func stroke(_ pose: PoseFrame, in rect: CGRect, ctx: GraphicsContext, color: Color) {
        let neighbors = Skeleton.bones.filter { $0.0 == problem.highlightJoint || $0.1 == problem.highlightJoint }
        let style = StrokeStyle(lineWidth: 2.4, lineCap: .round)
        for (a, b) in neighbors {
            guard let pa = pose.joints[a], let pb = pose.joints[b] else { continue }
            var path = Path()
            path.move(to: Skeleton.project(pa, in: rect))
            path.addLine(to: Skeleton.project(pb, in: rect))
            ctx.stroke(path, with: .color(color), style: style)
        }
    }
}

#Preview("Skeleton comparison") {
    let mock = MockData.problems[0]
    return SkeletonComparison(you: mock.youPose, standard: mock.stdPose, highlight: mock.highlightJoint)
        .frame(width: 280, height: 360)
        .background(StageBackground())
        .padding()
        .preferredColorScheme(.light)
}
