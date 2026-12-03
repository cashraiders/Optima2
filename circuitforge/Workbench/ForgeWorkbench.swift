import Foundation
import Observation

@MainActor
@Observable
final class ForgeWorkbench {
    private struct Vault: Codable {
        var designs: [ForgeDesign]
        var active: UUID?
        var version: Int?
    }

    private enum Key {
        static let vault = "circuitforge.v1.vault"
        static let onboarding = "circuitforge.v1.onboarding"
        static let grid = "circuitforge.v1.grid"
        static let haptics = "circuitforge.v1.haptics"
        static let resolution = "circuitforge.v1.samples"
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var solveTask: Task<ForgeRun, Error>?
    @ObservationIgnored private var solveID = UUID()
    private var undoStack: [ForgeDesign] = []
    private var redoStack: [ForgeDesign] = []

    private(set) var design: ForgeDesign
    private(set) var designs: [ForgeDesign]
    private(set) var topology: ForgeTopology
    private(set) var hasOnboarded: Bool
    var showGrid: Bool { didSet { defaults.set(showGrid, forKey: Key.grid) } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: Key.haptics) } }
    var resolution: Int { didSet { defaults.set(resolution, forKey: Key.resolution) } }

    var focused: UUID?
    var pendingPart: ForgePartPlacement?
    var schematicZoom = 1.0
    var boardZoom = 1.0
    var joining: ForgePin?
    var moving = false
    var status: String?
    var result: ForgeRun?
    var running = false
    var duration: Double?
    var probeNet: Int?
    var probeBranch: UUID?
    var referenceNet = 0
    var companionNet: Int?
    var layer: ForgeLayer = .top
    var traceWidth: Double = 4
    var routeStart: ForgePin?
    var routeTarget: ForgePin?
    var routePoints: [ForgePoint] = []
    var placing = false
    var boardFocus: UUID?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let vault = defaults.data(forKey: Key.vault).flatMap { try? JSONDecoder().decode(Vault.self, from: $0) }
        var saved = vault?.designs ?? []
        if vault?.version == nil, let first = saved.first, Self.isUneditedLegacyStarter(first) {
            saved.removeFirst()
        }
        let design = saved.first { $0.id == vault?.active } ?? saved.first ?? ForgeDesign(title: "")
        self.design = design
        designs = saved
        topology = ForgeTopology(design)
        hasOnboarded = defaults.bool(forKey: Key.onboarding)
        showGrid = defaults.object(forKey: Key.grid) as? Bool ?? true
        haptics = defaults.object(forKey: Key.haptics) as? Bool ?? true
        let savedResolution = defaults.integer(forKey: Key.resolution)
        resolution = [256, 768, 1536, 3072].contains(savedResolution) ? savedResolution : 768
        if let vault, vault.version == nil { persist() }
    }

    var hasActiveProject: Bool { !designs.isEmpty }
    var selectedPart: ForgePart? { design.parts.first { $0.id == focused } }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var estimatedDuration: Double { duration ?? ForgeSolver.suggestedDuration(design) }
    var errors: Int { topology.issues.filter { $0.severity == .error }.count }
    var missingRoutes: [ForgeWire] { ForgeRouting.missing(design, topology: topology) }
    var signal: [Double] {
        if let branch = probeBranch { return result?.signal(net: nil, branch: branch) ?? [] }
        return voltageSignal(for: probeNet)
    }
    var companionSignal: [Double] { probeBranch == nil ? voltageSignal(for: companionNet) : [] }

    private func voltageSignal(for net: Int?) -> [Double] {
        guard let result else { return [] }
        let samples = result.signal(net: net, branch: nil)
        if referenceNet == 0 { return samples }
        return zip(samples, result.signal(net: referenceNet, branch: nil)).map { $0.0 - $0.1 }
    }

    func completeOnboarding() {
        hasOnboarded = true
        defaults.set(true, forKey: Key.onboarding)
    }

    @discardableResult
    func create(title: String) -> Bool {
        let name = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        guard !name.isEmpty else { return false }
        return insert(ForgeDesign(title: name))
    }

    @discardableResult
    func insert(_ project: ForgeDesign) -> Bool {
        guard designs.count < 50 else { return false }
        designs.append(project)
        switchProject(project.id)
        return true
    }

    func switchProject(_ id: UUID) {
        guard let next = designs.first(where: { $0.id == id }), next.id != design.id else { return }
        activate(next)
    }

    func deleteProject(_ id: UUID) {
        designs.removeAll { $0.id == id }
        if id == design.id {
            activate(designs.first ?? ForgeDesign(title: ""))
        } else {
            persist()
        }
    }

    private func activate(_ next: ForgeDesign) {
        undoStack.removeAll()
        redoStack.removeAll()
        clearSelection()
        schematicZoom = 1
        boardZoom = 1
        duration = nil
        apply(next)
    }

    func rename(_ title: String) {
        let clean = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        guard !clean.isEmpty else { return }
        change(invalidatesRun: false) { $0.title = clean }
    }

    func preparePart(_ placement: ForgePartPlacement) -> Bool {
        let parameters = placement.family.parameters
        guard hasActiveProject, design.parts.count < ForgeDesign.partLimit,
              parameters.count == placement.values.count,
              zip(parameters, placement.values).allSatisfy({ $0.0.accepts($0.1) }) else { return false }
        pendingPart = placement
        joining = nil
        moving = false
        status = "Tap the schematic to place the \(placement.family.title.lowercased())."
        return true
    }

    func placePart(at point: ForgePoint? = nil) {
        guard let placement = pendingPart, hasActiveProject, design.parts.count < ForgeDesign.partLimit else { return }
        change {
            $0.append(placement.family, values: placement.values, at: point?.snapped.clamped(margin: 48))
            $0.parts[$0.parts.count - 1].vertical = placement.vertical
        }
        pendingPart = nil
        focused = design.parts.last?.id
        status = "\(placement.family.title) placed."
    }

    func cancelPlacement() {
        pendingPart = nil
        status = nil
    }

    func update(_ id: UUID, values: [Double], vertical: Bool) {
        guard let i = design.parts.firstIndex(where: { $0.id == id }) else { return }
        change(invalidatesRun: design.parts[i].values != values) { design in
            let previous = design.parts[i]
            if previous.vertical != vertical {
                design.board.orient(previous, vertical: design.board.vertical(previous))
            }
            design.parts[i].values = values
            design.parts[i].vertical = vertical
        }
    }

    func remove(_ id: UUID) {
        change { $0.remove(id) }
        if boardFocus == id { boardFocus = nil }
        focused = nil
        joining = nil
        cancelRoute()
    }

    func move(_ id: UUID, to point: ForgePoint, board: Bool) {
        guard let i = design.parts.firstIndex(where: { $0.id == id }) else { return }
        let target = point.snapped.clamped(margin: 48)
        if board {
            change(invalidatesRun: false) {
                guard $0.board.center($0.parts[i]) != target else { return }
                $0.board.placements[id] = target
                $0.board.traces.removeAll { $0.a.part == id || $0.b.part == id }
            }
        } else {
            change(invalidatesRun: false) {
                guard $0.parts[i].point != target else { return }
                if $0.board.placements[id] == nil { $0.board.placements[id] = $0.board.center($0.parts[i]) }
                $0.parts[i].point = target
            }
        }
    }

    func rotateFootprint(_ id: UUID) {
        guard let part = design.lookup[id], part.family != .ground else { return }
        let next = !design.board.vertical(part)
        let wasRouted = design.board.traces.contains { $0.a.part == id || $0.b.part == id }
        change(invalidatesRun: false) {
            $0.board.orient(part, vertical: next)
            $0.board.traces.removeAll { $0.a.part == id || $0.b.part == id }
        }
        cancelRoute()
        status = wasRouted ? "\(part.name) rotated. Route its pads again." : "\(part.name) footprint rotated."
    }

    func touchPin(_ pin: ForgePin) {
        guard let first = joining else {
            joining = pin
            status = "Select a terminal to connect to \(design.pinName(pin))."
            return
        }
        joining = nil
        guard first != pin else { status = "Connection canceled."; return }
        guard design.wires.count < 240 else { status = "This design reached its wire limit."; return }
        guard !design.wires.contains(where: { $0.links(first, pin) }) else {
            status = "These terminals already share a wire."
            return
        }
        change { $0.wires.append(.init(a: first, b: pin)) }
        status = "\(design.pinName(first)) connected to \(design.pinName(pin))."
    }

    func removeWire(_ id: UUID) {
        change {
            $0.wires.removeAll { $0.id == id }
            let updated = ForgeTopology($0)
            $0.board.traces.removeAll { updated.index[$0.a] != updated.index[$0.b] }
        }
        cancelRoute()
    }

    func armNextRoute() {
        guard let next = missingRoutes.first else {
            status = "All schematic connections are routed."
            return
        }
        placing = false
        routeStart = next.a
        routeTarget = next.b
        routePoints = []
        status = "Route \(design.pinName(next.a)) to \(design.pinName(next.b))."
    }

    func touchPad(_ pin: ForgePin) {
        guard let start = routeStart else {
            routeStart = pin
            status = "Tap the grid for bends or select another pad on this net."
            return
        }
        if pin == start { cancelRoute(); return }
        guard let net = topology.index[start], topology.index[pin] == net else {
            status = "\(design.pinName(pin)) belongs to a different net."
            return
        }
        guard !design.board.traces.contains(where: { ($0.a == start && $0.b == pin || $0.b == start && $0.a == pin) &&
            $0.layer == layer }) else {
            status = "This connection is already routed on \(layer.rawValue.lowercased())."
            return
        }
        guard let first = design.lookup[start.part], let last = design.lookup[pin.part] else { return }
        let origin = design.board.pad(first, start.index)
        let end = design.board.pad(last, pin.index)
        let lastPoint = routePoints.last ?? origin
        let tail = ForgeRouting.orthogonal(lastPoint, end, horizontal: !design.board.vertical(last))
        guard design.board.traces.count < 240 else { status = "This design reached its copper limit."; return }
        let corners = routePoints + Array(tail.dropFirst().dropLast())
        change(invalidatesRun: false) {
            $0.board.traces.append(.init(a: start, b: pin, layer: layer, corners: corners, width: traceWidth))
        }
        cancelRoute()
        status = "Trace added on \(layer.rawValue.lowercased())."
    }

    func appendWaypoint(_ point: ForgePoint) {
        guard let pin = routeStart, let part = design.lookup[pin.part], routePoints.count < 60 else { return }
        let landing = point.snapped.clamped(margin: 16)
        let last = routePoints.last ?? design.board.pad(part, pin.index)
        guard last != landing else { return }
        routePoints += ForgeRouting.orthogonal(last, landing, horizontal: !design.board.vertical(part)).dropFirst()
    }

    func completeSuggestedRoute() {
        guard let target = routeTarget, let start = routeStart else { return }
        if routePoints.isEmpty {
            guard let route = ForgeRouting.route(design, from: start, to: target, layer: layer,
                                                  width: traceWidth, topology: topology) else {
                status = "No clear path on this layer. Try the other layer, a narrower trace, or move a footprint."
                return
            }
            routePoints = Array(route.dropFirst().dropLast())
        }
        touchPad(target)
    }

    func cancelRoute() {
        routeStart = nil
        routeTarget = nil
        routePoints.removeAll()
    }

    func removeTrace(_ id: UUID) {
        change(invalidatesRun: false) { $0.board.traces.removeAll { $0.id == id } }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(design)
        clearSelection()
        apply(previous)
        status = "Edit undone."
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(design)
        clearSelection()
        apply(next)
        status = "Edit restored."
    }

    func measure(_ pin: ForgePin) {
        probeNet = topology.index[pin]
        probeBranch = nil
    }

    func simulate() async throws -> Bool {
        guard hasActiveProject, !running else { return false }
        let project = design, duration = estimatedDuration, samples = resolution
        let id = UUID()
        solveID = id
        running = true
        let task = Task.detached(priority: .userInitiated) {
            try ForgeSolver.run(project, duration: duration, samples: samples)
        }
        solveTask = task
        defer {
            if solveID == id {
                running = false
                solveTask = nil
            }
        }
        let measured = try await task.value
        guard solveID == id else { return false }
        result = measured
        if probeBranch == nil && (probeNet == nil || !measured.nets.contains { $0.id == probeNet }) {
            let preferred = project.parts.last(where: { $0.family.isChip }).map { $0.pin($0.family.pins.count - 1) }
                ?? project.parts.first(where: { $0.family == .resistor })?.pin(1)
            probeNet = preferred.flatMap { measured.pinNets[$0] }.flatMap { $0 == 0 ? nil : $0 }
                ?? measured.nets.first(where: { $0.id > 0 })?.id ?? 0
        }
        return true
    }

    func stopRun() {
        solveID = UUID()
        solveTask?.cancel()
        solveTask = nil
        running = false
    }

    private func clearSelection() {
        focused = nil
        pendingPart = nil
        joining = nil
        moving = false
        boardFocus = nil
        placing = false
        status = nil
        cancelRoute()
    }

    private func change(invalidatesRun: Bool = true, _ transform: (inout ForgeDesign) -> Void) {
        guard hasActiveProject else { return }
        var candidate = design
        transform(&candidate)
        guard candidate != design else { return }
        undoStack.append(design)
        if undoStack.count > 40 { undoStack.removeFirst() }
        redoStack.removeAll()
        apply(candidate, invalidatesRun: invalidatesRun)
    }

    private func apply(_ candidate: ForgeDesign, invalidatesRun: Bool = true) {
        design = candidate
        if invalidatesRun {
            topology = ForgeTopology(candidate)
            stopRun()
            result = nil
            probeNet = nil
            probeBranch = nil
            referenceNet = 0
            companionNet = nil
        }
        if let i = designs.firstIndex(where: { $0.id == candidate.id }) { designs[i] = candidate }
        persist()
    }

    private static func isUneditedLegacyStarter(_ design: ForgeDesign) -> Bool {
        guard design.title == "RC Pulse Lab", design.parts.count == 4, design.wires.count == 4,
              design.board == ForgeBoard() else { return false }
        let families: [ForgeFamily] = [.pulse, .resistor, .capacitor, .ground]
        let positions: [ForgePoint] = [.init(x: 76, y: 154), .init(x: 205, y: 76),
                                      .init(x: 336, y: 154), .init(x: 205, y: 252)]
        for i in families.indices {
            let part = design.parts[i]
            guard part.family == families[i], part.name == part.family.prefix + "1",
                  part.point == positions[i], part.vertical == (i == 0 || i == 2),
                  part.values == part.family.parameters.map(\.initial) else { return false }
        }
        let parts = design.parts
        let endpoints = [(parts[0].pin(0), parts[1].pin(0)), (parts[1].pin(1), parts[2].pin(0)),
                         (parts[2].pin(1), parts[3].pin(0)), (parts[0].pin(1), parts[3].pin(0))]
        return zip(design.wires, endpoints).allSatisfy { $0.0.a == $0.1.0 && $0.0.b == $0.1.1 }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(Vault(designs: designs, active: hasActiveProject ? design.id : nil, version: 2)) {
            defaults.set(data, forKey: Key.vault)
        }
    }
}
