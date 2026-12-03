import Foundation

enum ForgeSolveFault: LocalizedError {
    case topology, singular, settling, range
    var errorDescription: String? {
        switch self {
        case .topology: "Resolve the connection errors before running."
        case .singular: "The circuit has conflicting ideal sources or a singular connection. Check the schematic."
        case .settling: "The behavioral components did not settle. Check logic feedback and source levels."
        case .range: "A computed value exceeded the supported range. Check values and source connections."
        }
    }
}

struct ForgeRun: Sendable {
    let step: Double
    let nets: [ForgeNet]
    let pinNets: [ForgePin: Int]
    let voltages: [[Double]]
    let currents: [UUID: [Double]]
    let power: [UUID: Double]

    var count: Int { voltages.first?.count ?? 0 }
    var duration: Double { Double(max(0, count - 1)) * step }

    func signal(net: Int?, branch: UUID?) -> [Double] {
        if let branch { return currents[branch] ?? [] }
        guard let net, voltages.indices.contains(net) else { return [] }
        return voltages[net]
    }
}

private struct ForgeLU {
    let size: Int
    var factors: [Double]
    var swaps: [Int]

    init(_ matrix: [Double], size: Int) throws {
        self.size = size
        factors = matrix
        swaps = Array(0..<size)
        for column in 0..<size {
            var pivot = column
            for row in (column + 1)..<size where abs(factors[row * size + column]) > abs(factors[pivot * size + column]) {
                pivot = row
            }
            guard abs(factors[pivot * size + column]) > 1e-13 else { throw ForgeSolveFault.singular }
            swaps[column] = pivot
            if column != pivot {
                for i in 0..<size { factors.swapAt(pivot * size + i, column * size + i) }
            }
            for row in (column + 1)..<size {
                let i = row * size + column
                guard factors[i] != 0 else { continue }
                factors[i] /= factors[column * size + column]
                for j in (column + 1)..<size { factors[row * size + j] -= factors[i] * factors[column * size + j] }
            }
        }
    }

    func solve(_ rhs: [Double]) -> [Double] {
        var x = rhs
        for i in 0..<size { x.swapAt(i, swaps[i]) }
        for i in 0..<size {
            for j in 0..<i { x[i] -= factors[i * size + j] * x[j] }
        }
        for i in (0..<size).reversed() {
            for j in (i + 1)..<size { x[i] -= factors[i * size + j] * x[j] }
            x[i] /= factors[i * size + i]
        }
        return x
    }
}

private struct ForgeBranch {
    let part: ForgePart
    let a: Int
    let b: Int
    let output: Int
    let source: Int?

    var nonlinear: Bool { part.family.isChip || part.family == .diode || part.family == .led }

    func sourceVoltage(_ time: Double) -> Double {
        let v = part.values
        switch part.family {
        case .pulse:
            let cycles = time * v[1]
            return cycles - floor(cycles) < v[2] / 100 ? v[0] : v[3]
        case .sine: return v[2] + v[0] * sin(2 * .pi * v[1] * time)
        default: return v[0]
        }
    }

    func conducts(_ x: [Double]) -> Bool {
        let first = a < 0 ? 0 : x[a]
        let second = b < 0 ? 0 : x[b]
        let v = part.values
        switch part.family {
        case .diode, .led: return first - second > v[0]
        case .comparator: return first > second
        case .inverter: return first < v[1]
        case .nand: return !(first >= v[1] && second >= v[1])
        case .nor: return first < v[1] && second < v[1]
        case .xor: return (first >= v[1]) != (second >= v[1])
        default: return false
        }
    }
}

enum ForgeSolver {
    static func suggestedDuration(_ design: ForgeDesign) -> Double {
        let frequencies = design.parts.filter { $0.family.isAC }.map { $0.values[1] }
        if let slow = frequencies.min() { return min(100, 3 / slow) }
        return 0.02
    }

    static func run(_ design: ForgeDesign, duration: Double, samples: Int) throws -> ForgeRun {
        guard duration.isFinite, duration > 0, (64...4096).contains(samples) else { throw ForgeSolveFault.range }
        let topology = ForgeTopology(design)
        guard !topology.issues.contains(where: { $0.severity == .error }) else { throw ForgeSolveFault.topology }
        let nodes = topology.nets.count - 1
        var size = nodes
        let branches: [ForgeBranch] = design.parts.filter { $0.family != .ground }.map { part in
            let source = part.family.isGenerator ? size : nil
            if source != nil { size += 1 }
            return ForgeBranch(part: part, a: (topology.index[part.pin(0)] ?? 0) - 1,
                               b: (topology.index[part.pin(1)] ?? 0) - 1,
                               output: (topology.index[part.pin(part.family.pins.count - 1)] ?? 0) - 1,
                               source: source)
        }
        let dt = duration / Double(samples - 1)
        var base = Array(repeating: 0.0, count: size * size)
        func stamp(_ matrix: inout [Double], _ a: Int, _ b: Int, _ g: Double) {
            if a >= 0 { matrix[a * size + a] += g }
            if b >= 0 { matrix[b * size + b] += g }
            if a >= 0 && b >= 0 {
                matrix[a * size + b] -= g
                matrix[b * size + a] -= g
            }
        }
        func injection(_ rhs: inout [Double], _ a: Int, _ b: Int, _ flow: Double) {
            if a >= 0 { rhs[a] -= flow }
            if b >= 0 { rhs[b] += flow }
        }
        func voltage(_ x: [Double], _ node: Int) -> Double { node >= 0 ? x[node] : 0 }

        for branch in branches {
            let a = branch.a, b = branch.b, v = branch.part.values[0]
            switch branch.part.family {
            case .resistor: stamp(&base, a, b, 1 / v)
            case .capacitor: stamp(&base, a, b, v * 1e-6 / dt)
            case .inductor: stamp(&base, a, b, dt / (v * 1e-3))
            case .dc, .sine, .pulse:
                guard let k = branch.source else { continue }
                if a >= 0 { base[a * size + k] += 1; base[k * size + a] += 1 }
                if b >= 0 { base[b * size + k] -= 1; base[k * size + b] -= 1 }
            case .diode, .led, .ground: break
            default: stamp(&base, branch.output, -1, 0.02)
            }
        }

        var x = Array(repeating: 0.0, count: size)
        var memory = Array(repeating: 0.0, count: branches.count)
        var wave = Array(repeating: [Double](), count: nodes + 1)
        var current = Array(repeating: [Double](), count: branches.count)
        var energy = Array(repeating: 0.0, count: branches.count)
        let nonlinear = branches.indices.filter { branches[$0].nonlinear }
        let junctions = nonlinear.filter { !branches[$0].part.family.isChip }
        let gates = nonlinear.filter { branches[$0].part.family.isChip }
        for i in wave.indices { wave[i].reserveCapacity(samples) }
        for i in current.indices { current[i].reserveCapacity(samples) }
        var factorCache: [UInt64: ForgeLU] = [:]

        for sample in 0..<samples {
            if sample.isMultiple(of: 32) { try Task.checkCancellation() }
            let t = Double(sample) * dt
            var rhs = Array(repeating: 0.0, count: size)
            for (i, branch) in branches.enumerated() {
                let value = branch.part.values[0]
                switch branch.part.family {
                case .capacitor: injection(&rhs, branch.a, branch.b, -memory[i] * value * 1e-6 / dt)
                case .inductor: injection(&rhs, branch.a, branch.b, memory[i])
                case .dc, .sine, .pulse:
                    if let source = branch.source { rhs[source] = branch.sourceVoltage(t) }
                default: break
                }
            }

            var settled = false
            for _ in 0..<24 {
                var drive = rhs
                var mask: UInt64 = 0
                for i in gates {
                    let branch = branches[i]
                    if branch.conducts(x) {
                        injection(&drive, branch.output, -1, -branch.part.values[0] * 0.02)
                    }
                }
                for (bit, i) in junctions.enumerated() {
                    let branch = branches[i]
                    if branch.conducts(x) {
                        mask |= UInt64(1) << bit
                        let (knee, resistance) = (branch.part.values[0], branch.part.values[1])
                        injection(&drive, branch.a, branch.b, -(1 / resistance - 1e-10) * knee)
                    }
                }
                let factor: ForgeLU
                if let cached = factorCache[mask] {
                    factor = cached
                } else {
                    var matrix = base
                    for (bit, i) in junctions.enumerated() {
                        let branch = branches[i]
                        let on = mask & (UInt64(1) << bit) != 0
                        stamp(&matrix, branch.a, branch.b, on ? 1 / branch.part.values[1] : 1e-10)
                    }
                    factor = try ForgeLU(matrix, size: size)
                    if factorCache.count < 32 { factorCache[mask] = factor }
                }
                let next = factor.solve(drive)
                guard next.allSatisfy({ $0.isFinite && abs($0) < 1e12 }) else { throw ForgeSolveFault.range }
                settled = nonlinear.allSatisfy { branches[$0].conducts(x) == branches[$0].conducts(next) }
                x = next
                if settled { break }
            }
            guard settled else { throw ForgeSolveFault.settling }

            wave[0].append(0)
            for node in 0..<nodes { wave[node + 1].append(x[node]) }
            for (i, branch) in branches.enumerated() {
                let difference = voltage(x, branch.a) - voltage(x, branch.b)
                let value = branch.part.values[0]
                var branchVoltage = difference
                let amps: Double
                switch branch.part.family {
                case .resistor: amps = difference / value
                case .capacitor:
                    amps = (difference - memory[i]) * value * 1e-6 / dt
                    memory[i] = difference
                case .inductor:
                    amps = memory[i] + difference * dt / (value * 1e-3)
                    memory[i] = amps
                case .diode, .led:
                    amps = difference * 1e-10 + max(0, difference - value) * (1 / branch.part.values[1] - 1e-10)
                case .dc, .sine, .pulse:
                    amps = branch.source.map { x[$0] } ?? 0
                case .ground: amps = 0
                default:
                    branchVoltage = voltage(x, branch.output)
                    amps = (branchVoltage - (branch.conducts(x) ? value : 0)) * 0.02
                }
                current[i].append(amps)
                let weight = sample == 0 || sample == samples - 1 ? 0.5 : 1
                energy[i] += branchVoltage * amps * weight
            }
        }
        return ForgeRun(step: dt, nets: topology.nets, pinNets: topology.index, voltages: wave,
                        currents: Dictionary(uniqueKeysWithValues: zip(branches.map(\.part.id), current)),
                        power: Dictionary(uniqueKeysWithValues: zip(branches.map(\.part.id), energy.map {
                            $0 / Double(samples - 1)
                        })))
    }
}

struct ForgeSignalMetrics {
    let minimum: Double
    let maximum: Double
    let average: Double
    let rms: Double
    let frequency: Double?

    init?(_ values: [Double], step: Double) {
        guard let min = values.min(), let max = values.max(), !values.isEmpty else { return nil }
        minimum = min
        maximum = max
        average = values.reduce(0, +) / Double(values.count)
        let energy = values.reduce(0) { $0 + $1 * $1 }
        rms = sqrt(energy / Double(values.count))
        let midpoint = (min + max) / 2
        var up: [Double] = []
        if max - min > 1e-9 {
            for i in 1..<values.count where values[i - 1] < midpoint && values[i] >= midpoint {
                let fraction = (midpoint - values[i - 1]) / (values[i] - values[i - 1])
                up.append((Double(i - 1) + fraction) * step)
            }
        }
        if up.count > 1, let first = up.first, let last = up.last, last > first {
            frequency = Double(up.count - 1) / (last - first)
        } else {
            frequency = nil
        }
    }
}

enum ForgeResistance: Equatable {
    case open
    case ohms(Double)
    case unavailable
}

extension ForgeSolver {
    static func resistance(_ design: ForgeDesign, between first: Int, and second: Int) -> ForgeResistance {
        let topology = ForgeTopology(design)
        guard topology.nets.contains(where: { $0.id == first }),
              topology.nets.contains(where: { $0.id == second }) else { return .unavailable }

        var shorts = ForgeUnion<Int>()
        for part in design.parts where part.family.isGenerator || part.family == .inductor {
            if let a = topology.index[part.pin(0)], let b = topology.index[part.pin(1)] {
                shorts.connect(a, b)
            }
        }
        let high = shorts.root(first), low = shorts.root(second)
        if high == low { return .ohms(0) }

        var connected = ForgeUnion<Int>()
        var edges: [(Int, Int, Double)] = []
        for part in design.parts where part.family == .resistor {
            guard let a = topology.index[part.pin(0)], let b = topology.index[part.pin(1)] else { continue }
            let left = shorts.root(a), right = shorts.root(b)
            if left != right {
                edges.append((left, right, 1 / part.values[0]))
                connected.connect(left, right)
            }
        }
        let root = connected.root(high)
        guard connected.root(low) == root else { return .open }
        let nodes = Set(edges.flatMap { [$0.0, $0.1] }).sorted().filter { $0 != low && connected.root($0) == root }
        let indices = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.element, $0.offset) })
        guard let source = indices[high] else { return .unavailable }
        let size = nodes.count
        var matrix = Array(repeating: 0.0, count: size * size)
        for (a, b, conductance) in edges {
            let left = indices[a], right = indices[b]
            if let left { matrix[left * size + left] += conductance }
            if let right { matrix[right * size + right] += conductance }
            if let left, let right {
                matrix[left * size + right] -= conductance
                matrix[right * size + left] -= conductance
            }
        }
        var current = Array(repeating: 0.0, count: size)
        current[source] = 1
        guard let factor = try? ForgeLU(matrix, size: size) else { return .unavailable }
        let result = factor.solve(current)[source]
        return result.isFinite && result >= 0 ? .ohms(result) : .unavailable
    }
}
