import Foundation

struct ForgePreset: Identifiable, Sendable {
    let family: ForgeFamily
    let values: [Double]

    var id: String { "\(family.rawValue):\(values.map(ForgeUnits.number).joined(separator: ":"))" }

    var title: String {
        zip(family.parameters, values).map { ForgeUnits.parameter($0.1, unit: $0.0.unit) }.joined(separator: " · ")
    }
}

enum ForgeReference {
    static let stock: [ForgeFamily: [ForgePreset]] = Dictionary(uniqueKeysWithValues: ForgeFamily.allCases.map { family in
        (family, stockValues(family).map { values in ForgePreset(family: family, values: values) })
    })

    static var count: Int { stock.values.reduce(0) { $0 + $1.count } }

    private static func stockValues(_ family: ForgeFamily) -> [[Double]] {
        let e12: [Double] = [1, 1.2, 1.5, 1.8, 2.2, 2.7, 3.3, 3.9, 4.7, 5.6, 6.8, 8.2]
        let e24: [Double] = [1, 1.1, 1.2, 1.3, 1.5, 1.6, 1.8, 2, 2.2, 2.4, 2.7, 3, 3.3,
                             3.6, 3.9, 4.3, 4.7, 5.1, 5.6, 6.2, 6.8, 7.5, 8.2, 9.1]
        let frequencies: [Double] = [1, 10, 50, 60, 100, 500, 1_000, 10_000]
        let levels: [Double] = [1, 1.8, 2.5, 3.3, 5, 12]
        switch family {
        case .resistor: return decades(e24, 0...6)
        case .capacitor: return decades(e12, -4...2)
        case .inductor: return decades(e12, -3...3)
        case .dc: return (1...100).map { [Double($0) / 4] }
        case .pulse:
            return levels.flatMap { voltage in frequencies.flatMap { frequency in
                [10.0, 25, 50, 75, 90].map { [voltage, frequency, $0, 0] }
            } }
        case .sine:
            return levels.flatMap { voltage in frequencies.flatMap { frequency in
                [-voltage, 0, voltage].map { [voltage, frequency, $0] }
            } }
        case .diode: return [[0.25, 5], [0.35, 5], [0.7, 10], [0.8, 4]]
        case .led: return [[1.8, 20], [2.1, 20], [2.4, 20], [3.0, 25], [3.3, 25]]
        case .ground: return []
        case .comparator: return levels.map { [$0] }
        default: return levels.map { [$0, $0 / 2] }
        }
    }

    private static func decades(_ series: [Double], _ exponents: ClosedRange<Int>) -> [[Double]] {
        exponents.flatMap { exponent in series.map { [$0 * pow(10, Double(exponent))] } }
    }
}
