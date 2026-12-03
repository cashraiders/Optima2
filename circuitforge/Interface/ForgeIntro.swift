import SwiftUI

struct ForgeIgnition: View {
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var start = Date()

    var body: some View {
        VStack(spacing: 27) {
            TimelineView(.animation(minimumInterval: 1 / 24, paused: reducedMotion)) { time in
                let progress = reducedMotion ? 0.75 : min(1, max(0, time.date.timeIntervalSince(start) / 0.75))
                ForgeIgnitionArt(progress: progress).frame(width: 190, height: 190)
            }
            VStack(spacing: 7) {
                ForgeWordmark()
                ForgeCap(text: "Opening workbench", color: ForgeInk.signal)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct ForgeIgnitionArt: View {
    let progress: Double

    var body: some View {
        ZStack {
            Canvas { context, size in
                let side = min(size.width, size.height)
                let scale = side / 100
                func point(_ x: Double, _ y: Double) -> CGPoint { .init(x: x * scale, y: y * scale) }
                let links: [[CGPoint]] = [
                    [point(5, 12), point(20, 12), point(33, 25), point(33, 35)],
                    [point(0, 42), point(12, 42), point(21, 50), point(34, 50)],
                    [point(4, 86), point(22, 86), point(36, 71), point(36, 66)],
                    [point(95, 10), point(78, 10), point(65, 24), point(65, 35)],
                    [point(100, 60), point(85, 60), point(76, 50), point(66, 50)],
                    [point(95, 93), point(82, 93), point(64, 75), point(64, 66)]
                ]
                for (i, row) in links.enumerated() {
                    var path = Path()
                    path.move(to: row[0])
                    for p in row.dropFirst() { path.addLine(to: p) }
                    context.stroke(path, with: .color(ForgeInk.line), lineWidth: 1.4)
                    let phase = min(1, max(0, (progress - Double(i) * 0.053) * 1.65))
                    let lit = path.trimmedPath(from: 0, to: phase)
                    let ink = i.isMultiple(of: 2) ? ForgeInk.signal : ForgeInk.accent
                    context.stroke(lit, with: .color(ink.opacity(0.20)), lineWidth: 6)
                    context.stroke(lit, with: .color(ink), lineWidth: 1.9)
                    if let p = lit.currentPoint {
                        context.fill(Path(ellipseIn: .init(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(ink))
                    }
                }
            }
            ForgeEmblem().frame(width: 67, height: 67)
                .scaleEffect(0.87 + progress * 0.13)
                .shadow(color: ForgeInk.accent.opacity(0.25 * progress), radius: 17)
        }
        .accessibilityHidden(true)
    }
}

struct ForgePiloting: View {
    private struct Page {
        let title: String
        let category: String
        let instructions: String
        let icon: String
        let color: Color
    }

    private let pages: [Page] = [
        .init(title: "Make the connection.", category: "Schematic",
              instructions: "Create a project and choose a component. Enter its values or select a preset, then tap the schematic to place it. Tap two terminals to wire them.",
              icon: "point.topleft.down.to.point.bottomright.curvepath", color: ForgeInk.accent),
        .init(title: "Put a probe on it.", category: "Instruments",
              instructions: "Run a simulation, then select a node voltage or branch current. Drag the scope cursor to inspect a sample.",
              icon: "waveform.path", color: ForgeInk.signal),
        .init(title: "Route the copper.", category: "Board",
              instructions: "Open Board and tap Next connection. Add bends on the grid, connect the pads, then run the board checks.",
              icon: "cpu", color: ForgeInk.amber)
    ]
    @State private var index = 0
    let done: () -> Void

    var body: some View {
        let page = pages[index]
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                ForgeWordmark()
                Spacer()
                Button("Skip", action: done)
                    .buttonStyle(ForgeActionStyle())
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack {
                        ForgeIgnitionArt(progress: 0.64 + Double(index) * 0.16).frame(width: 188, height: 188)
                        Image(systemName: page.icon).font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(ForgeInk.text)
                            .frame(width: 68, height: 68)
                            .background(ForgeInk.primaryBottom.gradient, in: .rect(cornerRadius: 17))
                            .overlay { RoundedRectangle(cornerRadius: 17).strokeBorder(page.color.opacity(0.65)) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 218)
                    .modifier(ForgeTile(fill: ForgeInk.deep))
                    HStack(spacing: 5) {
                        ForEach(pages.indices, id: \.self) { step in
                            Capsule().fill(step == index ? page.color : ForgeInk.line)
                                .frame(width: step == index ? 25 : 8, height: 4)
                        }
                    }
                    .accessibilityLabel("Step \(index + 1) of \(pages.count)")
                    ForgeCap(text: page.category, color: page.color)
                    Text(page.title).font(.system(size: 43, weight: .bold)).tracking(-1.6)
                        .foregroundStyle(ForgeInk.text).accessibilityAddTraits(.isHeader)
                    Text(page.instructions).font(.body).foregroundStyle(ForgeInk.secondary)
                }
                .padding(.top, 3)
            }
            HStack(spacing: 8) {
                if index > 0 {
                    ForgeIconKey(icon: "arrow.left", label: "Previous step") { index -= 1 }
                }
                Button {
                    if index == pages.count - 1 { done() } else { index += 1 }
                } label: {
                    Label(index == pages.count - 1 ? "Open workbench" : "Continue", systemImage: "arrow.right")
                }
                .buttonStyle(ForgeActionStyle(primary: true))
            }
        }
        .padding(ForgeSpacing.page)
        .padding(.top, 15)
        .padding(.bottom, 9)
    }
}
