import Foundation

enum ForgeRouting {
    static func orthogonal(_ a: ForgePoint, _ b: ForgePoint, horizontal: Bool) -> [ForgePoint] {
        let elbow = horizontal ? ForgePoint(x: b.x, y: a.y) : ForgePoint(x: a.x, y: b.y)
        return elbow == a || elbow == b ? [a, b] : [a, elbow, b]
    }

    static func direct(_ a: ForgePoint, _ b: ForgePoint, horizontal: Bool) -> [ForgePoint] {
        if horizontal {
            let x = (a.x + b.x) / 2
            return [a, .init(x: x, y: a.y), .init(x: x, y: b.y), b]
        }
        let y = (a.y + b.y) / 2
        return [a, .init(x: a.x, y: y), .init(x: b.x, y: y), b]
    }

    static func schematic(_ wire: ForgeWire, _ parts: [UUID: ForgePart]) -> [ForgePoint] {
        guard let a = parts[wire.a.part], let b = parts[wire.b.part] else { return [] }
        let p = a.pinPoint(wire.a.index), q = b.pinPoint(wire.b.index)
        let startVertical = a.vertical || a.family == .ground
        let endVertical = b.vertical || b.family == .ground
        if startVertical != endVertical { return orthogonal(p, q, horizontal: !startVertical) }
        return direct(p, q, horizontal: !startVertical)
    }

    static func missing(_ design: ForgeDesign, topology: ForgeTopology) -> [ForgeWire] {
        var joined = ForgeUnion<ForgePin>()
        for trace in design.board.traces where topology.index[trace.a] == topology.index[trace.b] {
            joined.connect(trace.a, trace.b)
        }
        var missing: [ForgeWire] = []
        for wire in design.wires where joined.root(wire.a) != joined.root(wire.b) {
            missing.append(wire)
            joined.connect(wire.a, wire.b)
        }
        let parts = design.lookup
        for net in topology.nets where net.id == 0 {
            let grounds = net.pins.filter { parts[$0.part]?.family == .ground }
            if let first = grounds.first {
                for pin in grounds.dropFirst() where joined.root(first) != joined.root(pin) {
                    missing.append(.init(a: first, b: pin))
                    joined.connect(first, pin)
                }
            }
        }
        return missing
    }

    static func route(_ design: ForgeDesign, from start: ForgePin, to target: ForgePin,
                      layer: ForgeLayer, width: Double, topology: ForgeTopology) -> [ForgePoint]? {
        let parts = design.lookup
        guard let first = parts[start.part], let last = parts[target.part],
              let net = topology.index[start], topology.index[target] == net else { return nil }
        let a = design.board.pad(first, start.index), b = design.board.pad(last, target.index)
        let margin = ForgeBoard.edgeClearance * ForgeBoard.unitsPerMillimeter + width / 2
        guard a != b, inside(a, margin: margin), inside(b, margin: margin) else { return nil }
        let gap = ForgeBoard.copperClearance * ForgeBoard.unitsPerMillimeter + width / 2
        let blockedPads = design.parts.flatMap { part in
            part.family.pins.indices.compactMap { i -> ForgeBox? in
                guard topology.index[part.pin(i)] != net else { return nil }
                let p = design.board.pad(part, i)
                return ForgeBox(p, p).expanded(ForgeBoard.padRadius + gap)
            }
        }
        let blockedTraces = design.board.traces.filter { $0.layer == layer && topology.index[$0.a] != net }.flatMap { trace in
            let points = design.board.points(trace, parts)
            return zip(points, points.dropFirst()).map { ForgeBox($0.0, $0.1).expanded(trace.width / 2 + gap) }
        }
        let obstacles = blockedPads + blockedTraces
        let horizontal = !(design.board.vertical(first) || first.family == .ground)
        for candidate in [orthogonal(a, b, horizontal: horizontal), orthogonal(a, b, horizontal: !horizontal),
                          direct(a, b, horizontal: horizontal), direct(a, b, horizontal: !horizontal)] {
            if zip(candidate, candidate.dropFirst()).allSatisfy({ start, end in
                let segment = ForgeBox(start, end)
                return !obstacles.contains { $0.intersects(segment) }
            }) {
                return simplify(candidate)
            }
        }
        return gridPath(a, b, margin: margin, obstacles: obstacles)
    }

    private static func inside(_ point: ForgePoint, margin: Double) -> Bool {
        (margin...(420 - margin)).contains(point.x) && (margin...(320 - margin)).contains(point.y)
    }

    private static func gridPath(_ start: ForgePoint, _ end: ForgePoint, margin: Double,
                                 obstacles: [ForgeBox]) -> [ForgePoint]? {
        let xs = Set(stride(from: 8.0, through: 412, by: 8).filter { $0 >= margin && $0 <= 420 - margin }
                     + [start.x, end.x]).sorted()
        let ys = Set(stride(from: 8.0, through: 312, by: 8).filter { $0 >= margin && $0 <= 320 - margin }
                     + [start.y, end.y]).sorted()
        let columns = xs.count, rows = ys.count
        guard let sx = xs.firstIndex(of: start.x), let sy = ys.firstIndex(of: start.y),
              let ex = xs.firstIndex(of: end.x), let ey = ys.firstIndex(of: end.y) else { return nil }
        let origin = sy * columns + sx, target = ey * columns + ex
        var blockedRight = Array(repeating: false, count: columns * rows)
        var blockedDown = blockedRight
        for box in obstacles {
            let horizontal = (0..<(columns - 1)).filter { xs[$0] <= box.x.upperBound && xs[$0 + 1] >= box.x.lowerBound }
            for y in ys.indices where box.y.contains(ys[y]) {
                for x in horizontal { blockedRight[y * columns + x] = true }
            }
            let vertical = (0..<(rows - 1)).filter { ys[$0] <= box.y.upperBound && ys[$0 + 1] >= box.y.lowerBound }
            for x in xs.indices where box.x.contains(xs[x]) {
                for y in vertical { blockedDown[y * columns + x] = true }
            }
        }

        var reached = Array(repeating: -1, count: columns * rows)
        reached[origin] = origin
        var queue = [origin]
        var head = 0
        func visit(_ next: Int, from current: Int) {
            if reached[next] == -1 {
                reached[next] = current
                queue.append(next)
            }
        }
        while head < queue.count && reached[target] == -1 {
            let current = queue[head]
            head += 1
            let x = current % columns, y = current / columns
            if x > 0 && !blockedRight[current - 1] { visit(current - 1, from: current) }
            if x + 1 < columns && !blockedRight[current] { visit(current + 1, from: current) }
            if y > 0 && !blockedDown[current - columns] { visit(current - columns, from: current) }
            if y + 1 < rows && !blockedDown[current] { visit(current + columns, from: current) }
        }
        guard reached[target] != -1 else { return nil }
        var path: [ForgePoint] = []
        var i = target
        while i != origin {
            path.append(.init(x: xs[i % columns], y: ys[i / columns]))
            i = reached[i]
        }
        path.append(start)
        let compact = simplify(path.reversed())
        return compact.count <= 66 ? compact : nil
    }

    private static func simplify(_ points: [ForgePoint]) -> [ForgePoint] {
        var result: [ForgePoint] = []
        for point in points {
            guard result.last != point else { continue }
            if result.count >= 2 {
                let a = result[result.count - 2], b = result[result.count - 1]
                if (a.x == b.x && b.x == point.x) || (a.y == b.y && b.y == point.y) {
                    result.removeLast()
                }
            }
            result.append(point)
        }
        return result
    }

    static func inspect(_ design: ForgeDesign) -> [ForgeIssue] {
        let topology = ForgeTopology(design)
        let parts = design.lookup
        let board = design.board
        var issues: [ForgeIssue] = []
        let pending = missing(design, topology: topology)
        for (index, first) in design.parts.enumerated() {
            for second in design.parts.dropFirst(index + 1) {
                let a = board.center(first), b = board.center(second)
                let halfWidth = (board.vertical(first) ? 13.0 : 29) + (board.vertical(second) ? 13 : 29)
                let halfHeight = (board.vertical(first) ? 29.0 : 13) + (board.vertical(second) ? 29 : 13)
                if abs(a.x - b.x) < halfWidth && abs(a.y - b.y) < halfHeight {
                    issues.append(.init(severity: .error, message: "\(first.name) and \(second.name) footprints overlap."))
                }
            }
        }
        let pads = design.parts.flatMap { part in
            part.family.pins.indices.map { (part.pin($0), board.pad(part, $0)) }
        }
        let padding = ForgeBoard.unitsPerMillimeter * ForgeBoard.edgeClearance
        let clearance = ForgeBoard.unitsPerMillimeter * ForgeBoard.copperClearance
        let radius = ForgeBoard.padRadius
        for (i, entry) in pads.enumerated() {
            let (pin, center) = entry
            if !inside(center, margin: padding + radius) {
                issues.append(.init(severity: .error, message: "\(design.pinName(pin)) lies outside the pad margin."))
            }
            for (other, adjacent) in pads.dropFirst(i + 1)
            where hypot(adjacent.x - center.x, adjacent.y - center.y) <= radius * 2 + clearance {
                issues.append(.init(severity: .error,
                                    message: "Pads \(design.pinName(pin)) and \(design.pinName(other)) lack clearance."))
            }
        }
        let traces = board.traces.compactMap { trace -> ForgeCopperGeometry? in
            ForgeCopperGeometry(trace, points: board.points(trace, parts))
        }
        for (i, geometry) in traces.enumerated() {
            let trace = geometry.trace
            let tag = "\(design.pinName(trace.a)) → \(design.pinName(trace.b))"
            let net = topology.index[trace.a]
            guard net != nil, net == topology.index[trace.b] else {
                issues.append(.init(severity: .error, message: "\(tag) bridges different nets."))
                continue
            }
            if geometry.points.contains(where: { !inside($0, margin: padding + trace.width / 2) }) {
                issues.append(.init(severity: .error, message: "\(tag) lies outside the copper margin."))
            }
            if geometry.segments.contains(where: { $0.x.lowerBound != $0.x.upperBound && $0.y.lowerBound != $0.y.upperBound }) {
                issues.append(.init(severity: .error, message: "\(tag) contains a non-orthogonal segment."))
            }

            let padSpacing = radius + trace.width / 2 + clearance
            for (pin, center) in pads where topology.index[pin] != net {
                let obstacle = ForgeBox(center, center).expanded(padSpacing)
                if geometry.bounds.intersects(obstacle) && geometry.segments.contains(where: { $0.intersects(obstacle) }) {
                    issues.append(.init(severity: .error, message: "\(tag) lacks clearance to \(design.pinName(pin))."))
                }
            }
            for other in traces.dropFirst(i + 1)
            where other.trace.layer == trace.layer && topology.index[other.trace.a] != net {
                let gap = trace.width / 2 + other.trace.width / 2 + clearance
                guard geometry.bounds.intersects(other.bounds.expanded(gap)) else { continue }
                let obstacles = other.segments.map { $0.expanded(gap) }
                if geometry.segments.contains(where: { segment in obstacles.contains { segment.intersects($0) } }) {
                    issues.append(.init(severity: .error,
                                        message: "Copper near \(tag) conflicts with \(design.pinName(other.trace.a))."))
                }
            }
        }
        if !pending.isEmpty {
            issues.append(.init(severity: .warning, message: "\(pending.count) unrouted connection\(pending.count == 1 ? "" : "s")."))
        }
        var seen = Set<String>()
        return issues.filter { seen.insert($0.message).inserted }
    }
}

private struct ForgeCopperGeometry {
    let trace: ForgeTrace
    let points: [ForgePoint]
    let bounds: ForgeBox
    let segments: [ForgeBox]

    init?(_ trace: ForgeTrace, points: [ForgePoint]) {
        guard let first = points.first else { return nil }
        var low = first
        var high = first
        for point in points.dropFirst() {
            low = .init(x: min(low.x, point.x), y: min(low.y, point.y))
            high = .init(x: max(high.x, point.x), y: max(high.y, point.y))
        }
        self.trace = trace
        self.points = points
        bounds = ForgeBox(low, high)
        segments = zip(points, points.dropFirst()).map { ForgeBox($0.0, $0.1) }
    }
}

private struct ForgeBox {
    let x: ClosedRange<Double>
    let y: ClosedRange<Double>

    init(_ a: ForgePoint, _ b: ForgePoint) {
        x = min(a.x, b.x)...max(a.x, b.x)
        y = min(a.y, b.y)...max(a.y, b.y)
    }

    func expanded(_ amount: Double) -> Self {
        Self(.init(x: x.lowerBound - amount, y: y.lowerBound - amount),
             .init(x: x.upperBound + amount, y: y.upperBound + amount))
    }

    func intersects(_ other: Self) -> Bool { x.overlaps(other.x) && y.overlaps(other.y) }
}
