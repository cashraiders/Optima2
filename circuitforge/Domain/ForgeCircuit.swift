import Foundation

struct ForgePoint: Codable, Hashable, Sendable {
    var x: Double
    var y: Double

    func offset(_ x: Double, _ y: Double) -> Self { .init(x: self.x + x, y: self.y + y) }

    func clamped(margin: Double = 0) -> Self {
        .init(x: min(420 - margin, max(margin, x)), y: min(320 - margin, max(margin, y)))
    }

    var snapped: Self { .init(x: (x / 8).rounded() * 8, y: (y / 8).rounded() * 8) }
}

enum ForgeFamily: String, CaseIterable, Identifiable, Codable, Sendable {
    case resistor, capacitor, inductor, diode, led, dc, pulse, sine, ground
    case inverter, nand, nor, xor, comparator

    var id: String { rawValue }

    var title: String {
        switch self {
        case .resistor: "Resistor"
        case .capacitor: "Capacitor"
        case .inductor: "Inductor"
        case .diode: "Diode"
        case .led: "Light-emitting diode"
        case .dc: "DC supply"
        case .pulse: "Pulse generator"
        case .sine: "Sine generator"
        case .ground: "Ground"
        case .inverter: "74HC04 · NOT"
        case .nand: "74HC00 · NAND"
        case .nor: "74HC02 · NOR"
        case .xor: "74HC86 · XOR"
        case .comparator: "Voltage comparator"
        }
    }

    var prefix: String {
        switch self {
        case .resistor: "R"
        case .capacitor: "C"
        case .inductor: "L"
        case .diode, .led: "D"
        case .dc, .pulse, .sine: "V"
        case .ground: "G"
        default: "U"
        }
    }

    var icon: String {
        switch self {
        case .resistor: "line.diagonal"
        case .capacitor: "pause"
        case .inductor: "waveform.path"
        case .diode: "arrowtriangle.right"
        case .led: "lightbulb"
        case .dc: "plusminus.circle"
        case .pulse: "waveform.path"
        case .sine: "sine.wave"
        case .ground: "line.3.horizontal.decrease"
        default: "cpu"
        }
    }

    var isGenerator: Bool { self == .dc || self == .pulse || self == .sine }
    var isChip: Bool { prefix == "U" }
    var isAC: Bool { self == .pulse || self == .sine }

    var category: ForgeShelf {
        if isChip { return .chips }
        if isGenerator || self == .ground { return .sources }
        return .passives
    }

    var pins: [String] {
        if self == .ground { return ["GND"] }
        if self == .inverter { return ["A", "Y"] }
        if isChip { return ["A", "B", "Y"] }
        if isGenerator { return ["+", "−"] }
        if self == .diode || self == .led { return ["A", "K"] }
        return ["1", "2"]
    }

    var parameters: [ForgeParameter] {
        switch self {
        case .resistor: [.init("Resistance", "Ω", 1_000, 0.001, 1e10)]
        case .capacitor: [.init("Capacitance", "µF", 1, 0.000001, 1e7)]
        case .inductor: [.init("Inductance", "mH", 10, 0.000001, 1e7)]
        case .diode: [.init("Forward voltage", "V", 0.7, 0.05, 30), .init("On resistance", "Ω", 10, 0.001, 1e5)]
        case .led: [.init("Forward voltage", "V", 1.8, 0.05, 30), .init("On resistance", "Ω", 20, 0.001, 1e5)]
        case .dc: [.init("Voltage", "V", 5, -1000, 1000)]
        case .pulse: [
            .init("High level", "V", 5, -1000, 1000), .init("Frequency", "Hz", 100, 0.01, 1e7),
            .init("Duty cycle", "%", 50, 1, 99), .init("Low level", "V", 0, -1000, 1000)
        ]
        case .sine: [.init("Amplitude", "V", 2, 0, 1000), .init("Frequency", "Hz", 100, 0.01, 1e7),
                     .init("Offset", "V", 0, -1000, 1000)]
        case .ground: []
        case .comparator: [.init("Output high", "V", 5, 0.1, 1000)]
        default: [.init("Output high", "V", 5, 0.1, 1000), .init("Input threshold", "V", 2.5, 0, 1000)]
        }
    }

    var note: String {
        switch self {
        case .resistor: "Linear resistance. Use it to set current or divide a voltage."
        case .capacitor: "Ideal capacitor, initially discharged. Stores energy in an electric field."
        case .inductor: "Ideal inductor with zero initial current. Opposes changes in branch current."
        case .diode, .led: "Piecewise-linear forward conduction with a configurable knee and on resistance."
        case .dc: "Ideal independent source. Pin + is referenced to pin −."
        case .pulse: "Square-wave source with independent high and low levels, frequency and duty cycle."
        case .sine: "Periodic voltage with adjustable amplitude and DC offset."
        case .ground: "Zero-volt reference. All ground symbols belong to the same electrical net."
        case .inverter: "One behavioral gate with a threshold input and an output referenced to ground."
        case .nand, .nor, .xor: "One behavioral gate from the named family. A and B drive Y through a 50 Ω output."
        case .comparator: "Y goes high when input A exceeds input B. Output is referenced to ground."
        }
    }
}

enum ForgeShelf: String, CaseIterable, Identifiable, Sendable {
    case all = "All", passives = "Passives", sources = "Sources", chips = "ICs"
    var id: String { rawValue }
}

struct ForgeParameter: Sendable {
    let name: String
    let unit: String
    let initial: Double
    let lower: Double
    let upper: Double

    init(_ name: String, _ unit: String, _ initial: Double, _ lower: Double, _ upper: Double) {
        self.name = name
        self.unit = unit
        self.initial = initial
        self.lower = lower
        self.upper = upper
    }

    func accepts(_ value: Double) -> Bool { value.isFinite && (lower...upper).contains(value) }
}

struct ForgePartPlacement {
    let family: ForgeFamily
    let values: [Double]
    let vertical: Bool
}

struct ForgePart: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var family: ForgeFamily
    var name: String
    var values: [Double]
    var point: ForgePoint
    var vertical = false

    func pinOffset(_ index: Int) -> ForgePoint {
        if family == .ground { return .init(x: 0, y: -23) }
        if family.pins.count == 3 {
            return index == 2 ? .init(x: 34, y: 0) : .init(x: -34, y: index == 0 ? -11 : 11)
        }
        let distance = index == 0 ? -33.0 : 33.0
        return vertical ? .init(x: 0, y: distance) : .init(x: distance, y: 0)
    }

    func pinPoint(_ index: Int) -> ForgePoint {
        let offset = pinOffset(index)
        return point.offset(offset.x, offset.y)
    }

    func pin(_ index: Int) -> ForgePin { .init(part: id, index: index) }

    var valueLabel: String {
        if family.isAC, values.count > 1 { return ForgeUnits.format(values[1], "Hz") }
        guard let parameter = family.parameters.first, let value = values.first else { return "" }
        return ForgeUnits.parameter(value, unit: parameter.unit)
    }
}

struct ForgePin: Codable, Hashable, Sendable {
    var part: UUID
    var index: Int
}

struct ForgeWire: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var a: ForgePin
    var b: ForgePin

    func links(_ first: ForgePin, _ second: ForgePin) -> Bool {
        (a == first && b == second) || (a == second && b == first)
    }
}

enum ForgeLayer: String, CaseIterable, Codable, Identifiable, Sendable {
    case top = "Top copper", bottom = "Bottom copper"
    var id: String { rawValue }
}

struct ForgeTrace: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var a: ForgePin
    var b: ForgePin
    var layer: ForgeLayer
    var corners: [ForgePoint]
    var width: Double
}

struct ForgeBoard: Codable, Equatable, Sendable {
    static let unitsPerMillimeter = 8.0
    static let padDiameter = 1.6
    static let drillDiameter = 0.8
    static let maskOpening = 1.8
    static let edgeClearance = 1.0
    static let copperClearance = 0.25
    static var padRadius: Double { padDiameter * unitsPerMillimeter / 2 }

    var placements: [UUID: ForgePoint] = [:]
    var orientations: [UUID: Bool]?
    var traces: [ForgeTrace] = []

    func center(_ part: ForgePart) -> ForgePoint {
        placements[part.id] ?? part.point.snapped.clamped(margin: 48)
    }

    func vertical(_ part: ForgePart) -> Bool { orientations?[part.id] ?? part.vertical }

    mutating func orient(_ part: ForgePart, vertical: Bool) {
        if orientations == nil { orientations = [:] }
        orientations?[part.id] = vertical
    }

    func pad(_ part: ForgePart, _ index: Int) -> ForgePoint {
        let origin = center(part)
        if part.family == .ground { return origin }
        let delta: ForgePoint
        if part.family.pins.count == 3 {
            delta = index == 2 ? .init(x: 24, y: 0) : .init(x: -24, y: index == 0 ? -8 : 8)
        } else {
            delta = .init(x: index == 0 ? -24 : 24, y: 0)
        }
        return vertical(part) ? origin.offset(-delta.y, delta.x) : origin.offset(delta.x, delta.y)
    }

    func points(_ trace: ForgeTrace, _ parts: [UUID: ForgePart]) -> [ForgePoint] {
        guard let a = parts[trace.a.part], let b = parts[trace.b.part] else { return [] }
        return [pad(a, trace.a.index)] + trace.corners + [pad(b, trace.b.index)]
    }
}

struct ForgeDesign: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var title: String
    var parts: [ForgePart] = []
    var wires: [ForgeWire] = []
    var board = ForgeBoard()

    var lookup: [UUID: ForgePart] { Dictionary(uniqueKeysWithValues: parts.map { ($0.id, $0) }) }

    func pinName(_ pin: ForgePin) -> String {
        guard let part = parts.first(where: { $0.id == pin.part }),
              part.family.pins.indices.contains(pin.index) else { return "Unknown pin" }
        return "\(part.name).\(part.family.pins[pin.index])"
    }

    mutating func append(_ family: ForgeFamily, values: [Double]? = nil, at point: ForgePoint? = nil) {
        var index = 1
        while parts.contains(where: { $0.name == "\(family.prefix)\(index)" }) { index += 1 }
        let steps = [64.0, 136.0, 208.0, 280.0, 352.0].flatMap { x in
            [64.0, 128.0, 192.0, 256.0].map { ForgePoint(x: x, y: $0) }
        }
        let open = steps.first { candidate in
            !parts.contains { abs($0.point.x - candidate.x) < 60 && abs($0.point.y - candidate.y) < 48 }
        }
        parts.append(.init(family: family, name: "\(family.prefix)\(index)",
                           values: values ?? family.parameters.map(\.initial),
                           point: point ?? open ?? .init(x: 64 + Double(parts.count % 5) * 72,
                                                         y: 50 + Double(parts.count % 7) * 36)))
    }

    mutating func remove(_ id: UUID) {
        parts.removeAll { $0.id == id }
        wires.removeAll { $0.a.part == id || $0.b.part == id }
        board.placements.removeValue(forKey: id)
        board.orientations?.removeValue(forKey: id)
        board.traces.removeAll { $0.a.part == id || $0.b.part == id }
    }

    static let partLimit = 40
}

enum ForgeUnits {
    static func format(_ value: Double, _ unit: String) -> String {
        let magnitude = abs(value)
        let factors: [(Double, String)] = [(1e9, "G"), (1e6, "M"), (1e3, "k"), (1, ""),
                                          (1e-3, "m"), (1e-6, "µ"), (1e-9, "n"), (1e-12, "p")]
        let (factor, prefix) = magnitude == 0 ? (1, "") : factors.first { magnitude >= $0.0 } ?? (1e-12, "p")
        return "\(number(value / factor)) \(prefix)\(unit)"
    }

    static func number(_ value: Double) -> String {
        String(format: "%.5g", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func editable(_ value: Double) -> String {
        let text = String(value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }

    static func parse(_ raw: String, locale: Locale) -> Double? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Double(text) { return value }
        if let separator = locale.decimalSeparator, separator != "." {
            return Double(text.replacingOccurrences(of: separator, with: "."))
        }
        return nil
    }

    static func validated(_ fields: [String], for family: ForgeFamily, locale: Locale) -> [Double]? {
        let values = fields.compactMap { parse($0, locale: locale) }
        let parameters = family.parameters
        guard values.count == fields.count, values.count == parameters.count,
              zip(parameters, values).allSatisfy({ $0.0.accepts($0.1) }) else { return nil }
        return values
    }

    static func parameter(_ value: Double, unit: String) -> String {
        switch unit {
        case "µF": format(value * 1e-6, "F")
        case "mH": format(value * 1e-3, "H")
        case "%": "\(number(value))%"
        default: format(value, unit)
        }
    }
}
