import SwiftUI

enum ForgeInk {
    static let base = rgb(0x0B111B)
    static let deep = rgb(0x101A29)
    static let panel = rgb(0x182333)
    static let raised = rgb(0x253246)
    static let line = rgb(0x35465D)
    static let edge = rgb(0x536982)
    static let secondary = rgb(0xB6C5D8)
    static let text = rgb(0xF5F8FD)
    static let accent = rgb(0x85BEFF)
    static let signal = rgb(0x9CCFE8)
    static let primaryTop = rgb(0x2F5C92)
    static let primaryBottom = rgb(0x244776)
    static let amber = rgb(0xEEBC89)
    static let coral = rgb(0xFF9A9A)
    static let comparison = rgb(0xC6BCFF)
    static let grid = rgb(0x49627E)

    private static func rgb(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static func mark(_ family: ForgeFamily) -> Color {
        switch family.category {
        case .sources: family == .ground ? secondary : accent
        case .chips: comparison
        default: signal
        }
    }

    static func copper(_ layer: ForgeLayer) -> Color { layer == .top ? amber : accent }
}

enum ForgeType {
    static func label(_ size: CGFloat = 10) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }
    static func reading(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .semibold, design: .monospaced) }
}

enum ForgeSpacing {
    static let page: CGFloat = 18
    static let corner: CGFloat = 17
    static let button: CGFloat = 12
}

struct ForgeBackdrop: View {
    var body: some View {
        ZStack {
            ForgeInk.base
            LinearGradient(colors: [ForgeInk.deep, ForgeInk.base, ForgeInk.deep],
                           startPoint: .top, endPoint: .bottomTrailing)
            RadialGradient(colors: [ForgeInk.primaryBottom.opacity(0.35), .clear],
                           center: .topTrailing, startRadius: 14, endRadius: 380)
            Canvas { context, size in
                let origin = CGPoint(x: size.width * 0.64, y: 30)
                var traces = Path()
                var pads = Path()
                for index in 0..<6 {
                    let x = origin.x + Double(index) * 15
                    let y = origin.y + Double(index) * 12
                    let joint = CGPoint(x: x, y: y)
                    traces.move(to: joint)
                    traces.addLine(to: .init(x: x, y: y + 71))
                    traces.addLine(to: .init(x: x + 61, y: y + 132))
                    traces.addLine(to: .init(x: size.width + 66, y: y + 132))
                    pads.addEllipse(in: .init(x: x - 2.4, y: y - 2.4, width: 4.8, height: 4.8))
                }
                context.stroke(traces, with: .color(ForgeInk.grid.opacity(0.28)), lineWidth: 0.8)
                context.stroke(pads, with: .color(ForgeInk.accent.opacity(0.22)), lineWidth: 1)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ForgeWordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            ForgeEmblem().frame(width: 28, height: 28)
            Text("CIRCUITFORGE")
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .tracking(1.7)
                .foregroundStyle(ForgeInk.text)
        }
        .accessibilityLabel("CircuitForge")
    }
}

struct ForgeEmblem: View {
    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height) / 26
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var outline = Path()
            outline.move(to: p(1, 8))
            outline.addLine(to: p(8, 1))
            outline.addLine(to: p(24, 1))
            outline.addLine(to: p(24, 17))
            outline.addLine(to: p(17, 24))
            outline.addLine(to: p(1, 24))
            outline.closeSubpath()
            context.fill(outline, with: .linearGradient(
                Gradient(colors: [ForgeInk.text, ForgeInk.accent]), startPoint: p(4, 4), endPoint: p(22, 23)
            ))
            var trace = Path()
            trace.move(to: p(5, 18))
            trace.addLine(to: p(10, 18))
            trace.addLine(to: p(10, 10))
            trace.addLine(to: p(16, 10))
            trace.addLine(to: p(16, 6))
            trace.addLine(to: p(20, 6))
            context.stroke(trace, with: .color(ForgeInk.base), style: .init(lineWidth: 1.9 * s, lineCap: .round, lineJoin: .round))
            for point in [p(5, 18), p(20, 6)] {
                context.fill(Path(ellipseIn: .init(x: point.x - s * 1.5, y: point.y - s * 1.5,
                                                  width: s * 3, height: s * 3)), with: .color(ForgeInk.base))
            }
        }
        .accessibilityHidden(true)
    }
}

struct ForgeCap: View {
    let text: String
    var color: Color = ForgeInk.secondary
    @ScaledMetric(relativeTo: .caption2) private var size = 10.0

    var body: some View {
        Text(text.uppercased())
            .font(ForgeType.label(size))
            .tracking(1.3)
            .foregroundStyle(color)
    }
}

struct ForgeTile: ViewModifier {
    var fill: Color = ForgeInk.panel
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: ForgeSpacing.corner)
                    .fill(fill)
                    .overlay {
                        RoundedRectangle(cornerRadius: ForgeSpacing.corner)
                            .fill(LinearGradient(colors: [ForgeInk.text.opacity(0.055), .clear],
                                                 startPoint: .top, endPoint: .bottom))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: ForgeSpacing.corner)
                            .strokeBorder(LinearGradient(colors: [ForgeInk.edge.opacity(0.64), ForgeInk.line],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
            }
    }
}

struct ForgeActionStyle: ButtonStyle {
    var primary = false
    var square = false

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if square {
            chrome(configuration, shape: RoundedRectangle(cornerRadius: ForgeSpacing.button))
                .frame(width: 44, height: 44)
        } else {
            chrome(configuration, shape: RoundedRectangle(cornerRadius: ForgeSpacing.button))
        }
    }

    private func chrome(_ configuration: Configuration, shape: RoundedRectangle) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(ForgeInk.text)
            .padding(.horizontal, square ? 0 : 13)
            .frame(minHeight: 44)
            .frame(maxWidth: primary || square ? .infinity : nil)
            .background {
                shape.fill(LinearGradient(colors: primary ? [ForgeInk.primaryTop, ForgeInk.primaryBottom]
                                                         : [ForgeInk.raised, ForgeInk.panel],
                                          startPoint: .top, endPoint: .bottom))
                    .overlay {
                        shape.strokeBorder(primary ? ForgeInk.accent.opacity(0.53) : ForgeInk.line)
                    }
            }
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct ForgeIconKey: View {
    let icon: String
    let label: String
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
        }
        .buttonStyle(ForgeActionStyle(primary: active, square: true))
        .accessibilityLabel(label)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct ForgeHeading: View {
    let title: String
    var context: String?
    let icon: String
    var tone = ForgeInk.accent
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 39.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                if let context {
                    ForgeCap(text: context, color: ForgeInk.secondary)
                }
                Text(title)
                    .font(.system(size: titleSize, weight: .bold))
                    .tracking(-1.35)
                    .foregroundStyle(ForgeInk.text)
                    .accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: icon)
                    .font(.system(size: 23, weight: .regular))
                    .foregroundStyle(tone)
                    .frame(width: 52, height: 52)
                    .background(tone.opacity(0.10), in: .rect(cornerRadius: 15))
                    .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(tone.opacity(0.24)) }
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 3)
    }
}

struct ForgeMetricsStrip: View {
    let readings: [ForgeReading]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 9))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 11))
        layout {
            ForEach(readings.indices, id: \.self) { index in
                if index > 0 {
                    if dynamicTypeSize.isAccessibilitySize {
                        ForgeRule()
                    } else {
                        Rectangle().fill(ForgeInk.line).frame(width: 1, height: 30)
                            .accessibilityHidden(true)
                    }
                }
                readings[index]
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .modifier(ForgeTile(fill: ForgeInk.deep))
    }
}

struct ForgeRule: View {
    var body: some View {
        Rectangle().fill(ForgeInk.line).frame(height: 1).accessibilityHidden(true)
    }
}

struct ForgeModeSelector<Mode: Hashable>: View {
    let label: String
    let modes: [Mode]
    @Binding var selection: Mode
    let title: (Mode) -> String
    var marker: ((Mode) -> Color)?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(modes, id: \.self) { mode in
                let selected = mode == selection
                Button {
                    selection = mode
                } label: {
                    HStack(spacing: 6) {
                        if let marker {
                            Circle().fill(marker(mode)).frame(width: 6, height: 6).accessibilityHidden(true)
                        }
                        Text(title(mode))
                            .font(.caption.weight(selected ? .bold : .medium))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                            .minimumScaleFactor(0.77)
                    }
                    .foregroundStyle(selected ? ForgeInk.text : ForgeInk.secondary)
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(selected ? ForgeInk.raised : .clear, in: .rect(cornerRadius: 9))
                    .overlay {
                        if selected {
                            RoundedRectangle(cornerRadius: 9).strokeBorder(ForgeInk.accent.opacity(0.35))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(ForgeInk.base, in: .rect(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(ForgeInk.line) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct ForgeReading: View {
    let label: String
    let value: String
    var tone: Color = ForgeInk.text

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForgeCap(text: label)
            Text(value)
                .font(ForgeType.reading())
                .monospacedDigit()
                .foregroundStyle(tone)
                .minimumScaleFactor(0.62)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct ForgeSheetHeader: View {
    let title: String
    var subtitle: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title.bold()).tracking(-0.45).foregroundStyle(ForgeInk.text)
            if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(ForgeInk.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
}

struct ForgeSheetRow: View {
    let title: String
    var detail: String?
    let icon: String
    var tone: Color = ForgeInk.signal

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 16, weight: .medium))
                .foregroundStyle(tone)
                .frame(width: 38, height: 38)
                .background(tone.opacity(0.11), in: .rect(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(tone.opacity(0.19)) }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ForgeInk.text)
                if let detail { Text(detail).font(.caption).foregroundStyle(ForgeInk.secondary) }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 46)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct ForgeEmptyVault: View {
    let title: String
    let icon: String
    let bridge: ForgeBridge

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForgeWordmark()
                ForgeHeading(title: title, icon: icon)
                VStack(alignment: .leading, spacing: 12) {
                    Text("No projects yet").font(.title2.bold())
                    Text("Name a new circuit or import one from Files. Your projects stay on this device.")
                        .font(.subheadline).foregroundStyle(ForgeInk.secondary)
                    Button { bridge.open(.projects) } label: {
                        Label("Create or import project", systemImage: "square.stack")
                    }
                    .buttonStyle(ForgeActionStyle(primary: true))
                    .padding(.top, 4)
                }
                .padding(19)
                .modifier(ForgeTile())
            }
            .padding(.horizontal, ForgeSpacing.page)
            .padding(.top, 13)
        }
    }
}

struct ForgeZoomControl: View {
    @Binding var zoom: Double

    var body: some View {
        Menu {
            ForEach([1.0, 1.5, 2, 3], id: \.self) { factor in
                Button {
                    zoom = factor
                } label: {
                    if zoom == factor {
                        Label("\(Int(factor * 100))%", systemImage: "checkmark")
                    } else {
                        Text("\(Int(factor * 100))%")
                    }
                }
            }
        } label: {
            Label("\(Int(zoom * 100))%", systemImage: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ForgeInk.signal)
                .padding(6)
                .frame(minHeight: 32)
        }
        .accessibilityLabel("Canvas zoom, \(Int(zoom * 100)) percent")
    }
}
