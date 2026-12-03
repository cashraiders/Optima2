import Foundation

struct ForgeIssue: Identifiable, Sendable {
    enum Severity: String, Sendable { case error = "Error", warning = "Warning" }
    let severity: Severity
    let message: String
    var id: String { message }
}

struct ForgeUnion<Element: Hashable> {
    private var links: [Element: Element] = [:]

    mutating func root(_ item: Element) -> Element {
        guard let previous = links[item], previous != item else { return item }
        let result = root(previous)
        links[item] = result
        return result
    }

    mutating func connect(_ a: Element, _ b: Element) {
        let first = root(a)
        let second = root(b)
        if first != second { links[second] = first }
    }
}

struct ForgeNet: Sendable, Identifiable {
    let id: Int
    let pins: [ForgePin]
    let label: String
}

struct ForgeTopology {
    let nets: [ForgeNet]
    let index: [ForgePin: Int]
    let issues: [ForgeIssue]

    init(_ design: ForgeDesign) {
        let pins = design.parts.flatMap { part in part.family.pins.indices.map(part.pin) }
        let grounded = design.parts.filter { $0.family == .ground }.map { $0.pin(0) }
        var union = ForgeUnion<ForgePin>()
        var used = Set<ForgePin>()
        for wire in design.wires {
            union.connect(wire.a, wire.b)
            used.insert(wire.a)
            used.insert(wire.b)
        }
        if let first = grounded.first {
            for pin in grounded.dropFirst() { union.connect(first, pin) }
        }

        var numbers: [ForgePin: Int] = [:]
        if let first = grounded.first { numbers[union.root(first)] = 0 }
        var next = 1
        var index: [ForgePin: Int] = [:]
        var groups: [Int: [ForgePin]] = [:]
        for pin in pins {
            let root = union.root(pin)
            if numbers[root] == nil {
                numbers[root] = next
                next += 1
            }
            if let number = numbers[root] {
                index[pin] = number
                groups[number, default: []].append(pin)
            }
        }
        self.index = index
        nets = groups.keys.sorted().map { key in
            let terminals = groups[key] ?? []
            let name = terminals.first.map(design.pinName) ?? ""
            return .init(id: key, pins: terminals, label: key == 0 ? "GND" : "N\(key) · \(name)")
        }

        var issues: [ForgeIssue] = []
        if design.parts.isEmpty { issues.append(.init(severity: .error, message: "Place components to build a circuit.")) }
        if grounded.isEmpty { issues.append(.init(severity: .error, message: "Add a ground reference.")) }
        if !design.parts.contains(where: { $0.family.isGenerator || $0.family.isChip }) {
            issues.append(.init(severity: .error, message: "Add a voltage source or a driven behavioral IC."))
        }
        var physical = ForgeUnion<Int>()
        for part in design.parts {
            let terminals = part.family.pins.indices.map(part.pin)
            if part.family != .ground {
                for pin in terminals where !used.contains(pin) {
                    let output = part.family.isChip && pin.index == terminals.count - 1
                    if !output {
                        issues.append(.init(severity: .error, message: "\(design.pinName(pin)) is disconnected."))
                    }
                }
            }
            guard let first = index[part.pin(0)], let last = index[part.pin(1)] else { continue }
            if part.family.isChip {
                if let output = terminals.last.flatMap({ index[$0] }) { physical.connect(output, 0) }
            } else {
                physical.connect(first, last)
                if first == last {
                    let severity: ForgeIssue.Severity = part.family.isGenerator ? .error : .warning
                    issues.append(.init(severity: severity, message: "\(part.name) has both terminals on the same net."))
                }
            }
        }
        let reference = physical.root(0)
        if !grounded.isEmpty {
            for net in nets where physical.root(net.id) != reference {
                issues.append(.init(severity: .error, message: "\(net.label) has no electrical path to ground."))
            }
        }
        self.issues = issues
    }
}
