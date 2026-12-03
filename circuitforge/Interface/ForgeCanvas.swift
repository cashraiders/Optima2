import SwiftUI

struct ForgeCanvas: View {
    @Bindable var vm: ForgeWorkbench
    var board = false
    var forExport = false
    var inspect: (UUID) -> Void
    @GestureState private var drag: CGSize = .zero
    @State private var dragged: UUID?

    var body: some View {
        GeometryReader { space in
            let zoom = forExport ? 1 : board ? vm.boardZoom : vm.schematicZoom
            if zoom > 1 {
                ScrollView([.horizontal, .vertical], showsIndicators: true) {
                    mat(width: space.size.width * zoom)
                        .frame(width: space.size.width * zoom, height: space.size.height * zoom)
                }
                .scrollDisabled(board ? vm.placing : vm.moving)
            } else {
                mat(width: space.size.width)
            }
        }
        .clipped()
        .aspectRatio(420 / 320.0, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(board ? "Copper layout" : "Schematic canvas")
    }

    private func mat(width: CGFloat) -> some View {
        let scale = width / 420
        let parts = vm.design.lookup
        let awaitingPlacement = !board && vm.pendingPart != nil && !forExport
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [ForgeInk.deep, ForgeInk.base], startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                drawMat(context, size: size, scale: scale, parts: parts)
            }
            .accessibilityHidden(true)
            Rectangle().fill(.clear).contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { location in
                    guard scale > 0 else { return }
                    let target = ForgePoint(x: location.x / scale, y: location.y / scale)
                    if awaitingPlacement {
                        vm.placePart(at: target)
                    } else if board && !vm.placing {
                        vm.appendWaypoint(target)
                    } else if !board && vm.joining != nil {
                        vm.joining = nil
                        vm.status = "Connection canceled."
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Place component on schematic")
                .accessibilityIdentifier("schematicPlacementSurface")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { if awaitingPlacement { vm.placePart() } }
                .accessibilityHidden(!awaitingPlacement)
            if !awaitingPlacement {
                ForEach(vm.design.parts) { part in
                    let center = board ? vm.design.board.center(part) : part.point
                    partControl(part, center: center, scale: scale)
                    ForEach(part.family.pins.indices, id: \.self) { index in
                        if forExport || !(board ? vm.placing : vm.moving) {
                            pinControl(part, index: index, scale: scale)
                        }
                    }
                }
            }
        }
        .clipped()
    }

    private func partControl(_ part: ForgePart, center: ForgePoint, scale: CGFloat) -> some View {
        let editing = board ? vm.placing : vm.moving
        let moving = dragged == part.id ? drag : .zero
        return Button {
            if board {
                vm.boardFocus = part.id
                vm.status = "\(part.name) · move with Place or select its pads to route."
            } else {
                inspect(part.id)
            }
        } label: {
            Color.clear
                .frame(width: editing ? 56 : 32, height: editing ? 56 : 32)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("\(part.name), \(part.family.title)")
        .accessibilityHint(editing ? "Use the move actions to change placement" : board ? "Select footprint" : "Open component inspector")
        .accessibilityAction(named: "Move left") { if editing { vm.move(part.id, to: center.offset(-16, 0), board: board) } }
        .accessibilityAction(named: "Move right") { if editing { vm.move(part.id, to: center.offset(16, 0), board: board) } }
        .accessibilityAction(named: "Move up") { if editing { vm.move(part.id, to: center.offset(0, -16), board: board) } }
        .accessibilityAction(named: "Move down") { if editing { vm.move(part.id, to: center.offset(0, 16), board: board) } }
        .simultaneousGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .updating($drag) { value, state, _ in state = value.translation }
                .onChanged { _ in dragged = part.id }
                .onEnded { value in
                    vm.move(part.id, to: center.offset(value.translation.width / scale, value.translation.height / scale), board: board)
                    dragged = nil
                },
            including: editing ? .all : .none
        )
        .position(x: center.x * scale + moving.width, y: center.y * scale + moving.height)
    }

    private func pinControl(_ part: ForgePart, index: Int, scale: CGFloat) -> some View {
        let pin = part.pin(index)
        let origin = board ? vm.design.board.pad(part, index) : part.pinPoint(index)
        let selected = !forExport && (board ? vm.routeStart == pin : vm.joining == pin)
        let target = !forExport && board && vm.routeTarget == pin
        let color = selected ? ForgeInk.accent : target ? ForgeInk.text : board ? ForgeInk.copper(vm.layer) : ForgeInk.signal
        return Button {
            board ? vm.touchPad(pin) : vm.touchPin(pin)
        } label: {
            ZStack {
                if selected || target {
                    Circle().strokeBorder(color.opacity(0.6), lineWidth: 1.5).frame(width: 18, height: 18)
                }
                Circle()
                    .fill(selected ? color : ForgeInk.deep)
                    .overlay { Circle().strokeBorder(color, lineWidth: board ? 2 : 1.3) }
                    .frame(width: board ? max(8, ForgeBoard.padRadius * 2 * scale) : 7,
                           height: board ? max(8, ForgeBoard.padRadius * 2 * scale) : 7)
            }
            .frame(width: part.family.pins.count == 3 ? 22 : 30, height: part.family.pins.count == 3 ? 22 : 30)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(board ? "Pad" : "Terminal") \(vm.design.pinName(pin))")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .position(x: origin.x * scale, y: origin.y * scale)
    }

    private func displayCenter(_ part: ForgePart, scale: CGFloat) -> ForgePoint {
        var center = board ? vm.design.board.center(part) : part.point
        if dragged == part.id {
            center = center.offset(drag.width / scale, drag.height / scale).clamped(margin: 44)
        }
        return center
    }

    private func drawMat(_ context: GraphicsContext, size: CGSize, scale s: CGFloat, parts: [UUID: ForgePart]) {
        func point(_ p: ForgePoint) -> CGPoint { .init(x: p.x * s, y: p.y * s) }
        func line(_ positions: [ForgePoint], color: Color, width: CGFloat, dash: [CGFloat] = []) {
            guard let first = positions.first else { return }
            var path = Path()
            path.move(to: point(first))
            for position in positions.dropFirst() { path.addLine(to: point(position)) }
            context.stroke(path, with: .color(color), style: .init(lineWidth: width * s, lineCap: .round,
                                                                  lineJoin: .round, dash: dash.map { $0 * s }))
        }
        func caption(_ text: String, _ x: Double, _ y: Double, color: Color, size: CGFloat = 10) {
            context.draw(Text(text).font(ForgeType.label(size * s)).foregroundStyle(color), at: point(.init(x: x, y: y)))
        }

        if vm.showGrid {
            var major = Path()
            for x in stride(from: 16, through: 404, by: 64) {
                major.move(to: point(.init(x: Double(x), y: 10)))
                major.addLine(to: point(.init(x: Double(x), y: 310)))
            }
            for y in stride(from: 16, through: 304, by: 64) {
                major.move(to: point(.init(x: 10, y: Double(y))))
                major.addLine(to: point(.init(x: 410, y: Double(y))))
            }
            context.stroke(major, with: .color(ForgeInk.grid.opacity(0.27)), lineWidth: 0.6)
            var dots = Path()
            for y in stride(from: 16, through: 304, by: 16) {
                for x in stride(from: 16, through: 404, by: 16) {
                    dots.addEllipse(in: CGRect(x: Double(x) * s - 0.65, y: Double(y) * s - 0.65, width: 1.3, height: 1.3))
                }
            }
            context.fill(dots, with: .color(ForgeInk.grid.opacity(0.74)))
        }

        let border = Path(roundedRect: .init(x: 10 * s, y: 10 * s, width: size.width - 20 * s, height: size.height - 20 * s),
                          cornerRadius: 8 * s)
        context.stroke(border, with: .color(ForgeInk.grid.opacity(board ? 0.8 : 0.36)),
                       style: .init(lineWidth: 0.8, dash: board ? [] : [4, 4]))

        if board {
            for wire in vm.missingRoutes where !forExport {
                guard let a = parts[wire.a.part], let b = parts[wire.b.part] else { continue }
                let selected = vm.routeStart == wire.a && vm.routeTarget == wire.b
                line([vm.design.board.pad(a, wire.a.index), vm.design.board.pad(b, wire.b.index)],
                     color: ForgeInk.secondary.opacity(selected ? 0.72 : 0.36), width: 1.1, dash: [4, 5])
            }
            for trace in vm.design.board.traces.sorted(by: { $0.layer != vm.layer && $1.layer == vm.layer }) {
                let tone = ForgeInk.copper(trace.layer)
                if trace.a.part == dragged || trace.b.part == dragged { continue }
                line(vm.design.board.points(trace, parts), color: tone.opacity(trace.layer == vm.layer ? 0.95 : 0.37), width: trace.width)
            }
            if !forExport, let start = vm.routeStart, let part = parts[start.part] {
                line([vm.design.board.pad(part, start.index)] + vm.routePoints, color: ForgeInk.copper(vm.layer), width: vm.traceWidth,
                     dash: [5, 4])
            }
            caption("52.5 × 40 mm", 64, 294, color: ForgeInk.secondary)
            for center in [ForgePoint(x: 24, y: 24), .init(x: 396, y: 24), .init(x: 396, y: 296)] {
                let p = point(center)
                context.stroke(Path(ellipseIn: .init(x: p.x - 5 * s, y: p.y - 5 * s, width: 10 * s, height: 10 * s)),
                               with: .color(ForgeInk.grid), lineWidth: 1)
            }
        } else {
            var shown = parts
            if let dragged, var moving = shown[dragged] {
                moving.point = displayCenter(moving, scale: s)
                shown[dragged] = moving
            }
            for wire in vm.design.wires {
                let tone = vm.topology.index[wire.a] == 0 ? ForgeInk.secondary : ForgeInk.signal
                line(ForgeRouting.schematic(wire, shown), color: tone.opacity(0.84), width: 1.6)
            }
            for net in vm.topology.nets where net.id > 0 && net.pins.count > 1 {
                guard let pin = net.pins.last, let part = shown[pin.part] else { continue }
                let offset = part.pinPoint(pin.index)
                caption("N\(net.id)", offset.x + (part.vertical ? 13 : 0), offset.y - (part.vertical ? 10 : 11),
                        color: ForgeInk.signal.opacity(0.8), size: 9)
            }
        }

        for part in vm.design.parts {
            let center = displayCenter(part, scale: s)
            let tone = ForgeInk.mark(part.family)
            if board {
                let vertical = vm.design.board.vertical(part)
                let w = vertical ? 24.0 : 55.0, h = vertical ? 55.0 : 24.0
                let footprint = Path(roundedRect: .init(x: (center.x - w / 2) * s, y: (center.y - h / 2) * s,
                                                        width: w * s, height: h * s), cornerRadius: 5 * s)
                context.fill(footprint, with: .color(ForgeInk.raised.opacity(0.92)))
                context.stroke(footprint, with: .color(!forExport && vm.boardFocus == part.id ? ForgeInk.amber : ForgeInk.grid),
                               style: .init(lineWidth: 1, dash: [4, 3]))
                caption(part.name, center.x, center.y, color: ForgeInk.text, size: 11)
            } else {
                drawSymbol(part, center: center, color: tone, context: context, scale: s)
                let dx = part.vertical ? 27.0 : 0
                let dy = part.vertical ? -8.0 : part.family == .ground ? 24 : -24
                caption(part.name, center.x + dx, center.y + dy, color: ForgeInk.text, size: 12)
                if !part.valueLabel.isEmpty {
                    caption(part.valueLabel, center.x + dx + (part.vertical ? 6 : 0),
                            center.y + (part.vertical ? 7 : 24), color: ForgeInk.secondary, size: 11)
                }
            }
        }
    }

    private func drawSymbol(_ part: ForgePart, center: ForgePoint, color: Color, context: GraphicsContext, scale: CGFloat) {
        func p(_ x: Double, _ y: Double) -> CGPoint {
            let offset = part.vertical ? (y, x) : (x, y)
            return .init(x: (center.x + offset.0) * scale, y: (center.y + offset.1) * scale)
        }
        func stroke(_ points: [(Double, Double)]) {
            guard let first = points.first else { return }
            var path = Path()
            path.move(to: p(first.0, first.1))
            for (x, y) in points.dropFirst() { path.addLine(to: p(x, y)) }
            context.stroke(path, with: .color(color), style: .init(lineWidth: 1.8 * scale, lineCap: .round, lineJoin: .round))
        }
        if part.family == .ground {
            stroke([(0,-23), (0,0)]); stroke([(-12,0),(12,0)]); stroke([(-8,5),(8,5)]); stroke([(-4,10),(4,10)])
        } else if part.family.isChip {
            let y = part.family.pins.count == 3 ? -11.0 : 0.0
            let inputX = part.family.pins.count == 3 ? -34.0 : -33.0
            stroke([(inputX, y), (-20, y)])
            stroke([(20, 0), (part.family.pins.count == 3 ? 34 : 33, 0)])
            if part.family.pins.count == 3 { stroke([(-34, 11), (-20, 11)]) }
            let rect = CGRect(x: (center.x - 20) * scale, y: (center.y - 17) * scale, width: 40 * scale, height: 34 * scale)
            let body = Path(roundedRect: rect, cornerRadius: 4 * scale)
            context.fill(body, with: .color(ForgeInk.deep))
            context.stroke(body, with: .color(color), lineWidth: 1.5 * scale)
            let name = part.family == .comparator ? "CMP" : String(part.family.title.split(separator: " ").last ?? "IC")
            context.draw(Text(name).font(ForgeType.label(10 * scale)).foregroundStyle(color), at: p(0,0))
        } else if part.family.isGenerator {
            let rect = CGRect(x: (center.x - 17) * scale, y: (center.y - 17) * scale, width: 34 * scale, height: 34 * scale)
            let body = Path(ellipseIn: rect)
            context.fill(body, with: .color(ForgeInk.deep))
            context.stroke(body, with: .color(color), lineWidth: 1.8 * scale)
            stroke([(-33,0),(-17,0)]); stroke([(17,0),(33,0)])
            let icon = part.family == .dc ? "plusminus" : part.family == .sine ? "sine.wave" : "waveform.path"
            context.draw(Text(Image(systemName: icon)).font(.system(size: 15 * scale)).foregroundStyle(color), at: p(0,0))
        } else {
            switch part.family {
            case .resistor:
                stroke([(-33,0),(-20,0),(-16,-6),(-10,6),(-4,-6),(2,6),(8,-6),(14,6),(20,0),(33,0)])
            case .capacitor:
                stroke([(-33,0),(-4,0)]); stroke([(-4,-13),(-4,13)])
                stroke([(4,-13),(4,13)]); stroke([(4,0),(33,0)])
            case .inductor:
                stroke([(-33,0),(-18,0),(-15,-6),(-10,-9),(-6,-6),(-4,0),(-1,-6),(4,-9),(9,-6),(11,0),
                        (14,-6),(19,-9),(24,-6),(26,0),(33,0)])
            case .diode, .led:
                stroke([(-33,0),(-9,0)]); stroke([(-9,-10),(-9,10),(7,0),(-9,-10)])
                stroke([(7,-11),(7,11)]); stroke([(7,0),(33,0)])
                if part.family == .led { stroke([(-2,-13),(5,-20),(5,-16)]); stroke([(6,-12),(13,-19),(13,-15)]) }
            default: break
            }
        }
    }
}
