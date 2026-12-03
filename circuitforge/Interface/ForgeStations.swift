import SwiftUI
import StoreKit

struct ForgeBenchStation: View {
    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge
    let run: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    ForgeWordmark()
                    Spacer()
                    Button { bridge.open(.projects) } label: {
                        Label("Projects", systemImage: "square.stack")
                    }
                    .buttonStyle(ForgeActionStyle())
                }
                ForgeHeading(title: vm.design.title, context: "Schematic workbench", icon: "square.grid.2x2")
                ForgeMetricsStrip(readings: [
                    .init(label: "Components", value: String(vm.design.parts.count)),
                    .init(label: "Nets", value: String(vm.topology.nets.count)),
                    .init(label: "Run window", value: ForgeUnits.format(vm.estimatedDuration, "s"))
                ])

                VStack(spacing: 0) {
                    HStack {
                        HStack(spacing: 7) {
                            let empty = vm.design.parts.isEmpty
                            let hasIssues = !empty && vm.errors > 0
                            let tone = hasIssues ? ForgeInk.coral : ForgeInk.signal
                            Image(systemName: empty ? "square.dashed" : hasIssues ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(tone)
                                .accessibilityHidden(true)
                            ForgeCap(text: empty ? "Empty schematic" : hasIssues ? "\(vm.errors) to resolve" : "Circuit ready",
                                     color: tone)
                        }
                        Spacer()
                        ForgeZoomControl(zoom: $vm.schematicZoom)
                        Button { bridge.open(.checks) } label: {
                            Label("Check", systemImage: "checkmark.shield")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ForgeInk.text)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 8)
                        }
                        .accessibilityLabel("Check connections")
                    }
                    .padding(.leading, 13)
                    .padding(.trailing, 7)
                    .padding(.vertical, 5)
                    ForgeRule()
                    ForgeCanvas(vm: vm) { id in
                        vm.focused = id
                        bridge.open(.part)
                    }
                    .overlay {
                        if vm.design.parts.isEmpty && vm.pendingPart == nil {
                            VStack(spacing: 10) {
                                Image(systemName: "plus.rectangle.on.rectangle")
                                    .font(.title2)
                                    .foregroundStyle(ForgeInk.signal)
                                    .accessibilityHidden(true)
                                Button {
                                    bridge.open(.library)
                                } label: {
                                    Label("Place part", systemImage: "plus")
                                }
                                .buttonStyle(ForgeActionStyle(primary: true))
                                .frame(maxWidth: 168)
                            }
                            .padding(14)
                            .modifier(ForgeTile())
                        }
                    }
                    ForgeRule()
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: vm.moving ? "arrow.up.and.down.and.arrow.left.and.right" : "point.topleft.down.to.point.bottomright.curvepath")
                            .foregroundStyle(ForgeInk.signal)
                        Text(placementHint)
                            .foregroundStyle(ForgeInk.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .font(.caption)
                    .padding(11)
                    .frame(minHeight: 39, alignment: .leading)
                    .accessibilityIdentifier("benchStatus")
                }
                .modifier(ForgeTile())
                .clipShape(.rect(cornerRadius: ForgeSpacing.corner))

                if vm.pendingPart != nil {
                    HStack(spacing: 8) {
                        Button("Use next open position", systemImage: "scope") { vm.placePart() }
                            .buttonStyle(ForgeActionStyle(primary: true))
                        ForgeIconKey(icon: "xmark", label: "Cancel component placement") { vm.cancelPlacement() }
                    }
                } else {
                    ViewThatFits {
                        HStack(spacing: 8) { benchTools }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                if !vm.design.parts.isEmpty { placeButton }
                                ForgeIconKey(icon: "hand.draw", label: "Move components", active: vm.moving, action: toggleMove)
                            }
                            HStack(spacing: 8) { secondaryTools }
                        }
                    }
                }
                HStack(spacing: 8) {
                    Button {
                        run()
                    } label: {
                        Label(vm.running ? "Stop simulation" : "Run simulation", systemImage: vm.running ? "stop.fill" : "play.fill")
                    }
                    .buttonStyle(ForgeActionStyle(primary: true))
                    ForgeIconKey(icon: "slider.horizontal.3", label: "Simulation setup") { bridge.open(.setup) }
                    ForgeIconKey(icon: "square.and.arrow.up", label: "Export design") { bridge.open(.exports) }
                }
            }
            .padding(.horizontal, ForgeSpacing.page)
            .padding(.top, 9)
            .padding(.bottom, 17)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var placementHint: String {
        if let pending = vm.pendingPart { return "Tap the schematic to place the \(pending.family.title.lowercased())." }
        if vm.moving { return "Drag a symbol to move it." }
        return vm.status ?? "Tap a symbol to edit or two terminals to wire."
    }

    private var placeButton: some View {
        Button { bridge.open(.library) } label: { Label("Place part", systemImage: "plus") }
            .buttonStyle(ForgeActionStyle())
    }

    @ViewBuilder private var secondaryTools: some View {
        ForgeIconKey(icon: "list.bullet.rectangle", label: "Wires and nets") { bridge.open(.connections) }
        ForgeIconKey(icon: "arrow.uturn.backward", label: "Undo") { vm.undo() }
            .disabled(!vm.canUndo).opacity(vm.canUndo ? 1 : 0.45)
        ForgeIconKey(icon: "arrow.uturn.forward", label: "Redo") { vm.redo() }
            .disabled(!vm.canRedo).opacity(vm.canRedo ? 1 : 0.45)
    }

    @ViewBuilder private var benchTools: some View {
        if !vm.design.parts.isEmpty { placeButton }
        Spacer(minLength: 0)
        ForgeIconKey(icon: "hand.draw", label: "Move components", active: vm.moving, action: toggleMove)
        secondaryTools
    }

    private func toggleMove() {
        vm.moving.toggle()
        vm.joining = nil
    }
}

struct ForgeScopeStation: View {
    enum Instrument: String, CaseIterable, Identifiable {
        case scope = "Oscilloscope", meter = "Multimeter", analyzer = "Analyzer", power = "Power"
        var id: String { rawValue }
    }

    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge
    let run: () -> Void
    @State private var instrument: Instrument = .scope
    @State private var cursor = 0.5

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ForgeWordmark()
                    Spacer()
                    ForgeIconKey(icon: "slider.horizontal.3", label: "Simulation setup") { bridge.open(.setup) }
                    ForgeIconKey(icon: "square.and.arrow.up", label: "Export measurements") { bridge.open(.exports) }
                }
                ForgeHeading(title: "Signal desk", context: vm.design.title, icon: "waveform.path")
                ForgeModeSelector(label: "Instrument", modes: Instrument.allCases, selection: $instrument,
                                  title: { $0.rawValue })
                    .accessibilityIdentifier("instrumentPicker")
                if let result = vm.result {
                    if instrument == .power {
                        power(result)
                    } else {
                        Button { bridge.open(.nets) } label: {
                            HStack {
                                ForgeSheetRow(title: probeTitle, detail: probeDetail,
                                              icon: "point.3.connected.trianglepath.dotted", tone: ForgeInk.accent)
                                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(ForgeInk.signal)
                            }
                            .padding(10)
                            .modifier(ForgeTile())
                        }
                        .accessibilityLabel("Select probe, \(probeTitle)")
                        let values = vm.signal
                        let unit = vm.probeBranch == nil ? "V" : "A"
                        if let metrics = ForgeSignalMetrics(values, step: result.step) {
                            switch instrument {
                            case .scope: scope(values, metrics: metrics, result: result, unit: unit)
                            case .meter: meter(values, metrics: metrics, result: result, unit: unit)
                            case .analyzer:
                                analysis(metrics, result: result, unit: unit)
                                ForgeSpectrumPanel(values: values, step: result.step, unit: unit)
                            case .power: EmptyView()
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "waveform.path").font(.largeTitle).foregroundStyle(ForgeInk.signal)
                        Text("Capture a signal").font(.title2.bold()).foregroundStyle(ForgeInk.text)
                        Text("Run the active circuit to measure a net voltage or branch current.")
                            .foregroundStyle(ForgeInk.secondary).font(.subheadline)
                        Button { run() } label: {
                            Label(vm.running ? "Stop simulation" : "Run simulation", systemImage: vm.running ? "stop.fill" : "play.fill")
                        }.buttonStyle(ForgeActionStyle(primary: true))
                    }
                    .padding(17).frame(maxWidth: .infinity, alignment: .leading).modifier(ForgeTile())
                }
                if instrument == .meter {
                    ForgeOhmmeter(design: vm.design, nets: vm.topology.nets)
                        .id(vm.design.id)
                }
            }
            .padding(.horizontal, ForgeSpacing.page)
            .padding(.vertical, 9)
            .padding(.bottom, 17)
        }
        .onChange(of: vm.design.id) { _, _ in cursor = 0.5; instrument = .scope }
        .onChange(of: vm.probeNet) { _, _ in cursor = 0.5 }
        .onChange(of: vm.probeBranch) { _, _ in cursor = 0.5 }
    }

    private var probeTitle: String {
        if let branch = vm.probeBranch, let part = vm.design.lookup[branch] { return "\(part.name) · \(part.family.title)" }
        return vm.result?.nets.first { $0.id == vm.probeNet }?.label ?? "Ground"
    }

    private var probeDetail: String {
        if vm.probeBranch != nil { return "Signed branch current" }
        let reference = vm.topology.nets.first { $0.id == vm.referenceNet }?.label ?? "GND"
        return "Voltage relative to " + reference
    }

    private func scope(_ values: [Double], metrics: ForgeSignalMetrics, result: ForgeRun, unit: String) -> some View {
        let index = Int((Double(values.count - 1) * cursor).rounded())
        let companion = vm.companionSignal
        let lower = min(metrics.minimum, companion.min() ?? metrics.minimum)
        let upper = max(metrics.maximum, companion.max() ?? metrics.maximum)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                ForgeCap(text: "Oscilloscope", color: ForgeInk.accent)
                Spacer()
                ForgeCap(text: "\(values.count) samples")
            }
            if !companion.isEmpty {
                HStack(spacing: 12) {
                    ForgeCap(text: "A · " + probeTitle, color: ForgeInk.accent)
                    if let label = vm.topology.nets.first(where: { $0.id == vm.companionNet })?.label {
                        ForgeCap(text: "B · " + label, color: ForgeInk.comparison)
                    }
                }
            }
            HStack(spacing: 8) {
                VStack(alignment: .trailing) {
                    Text(ForgeUnits.format(upper, unit))
                    if upper != lower {
                        Spacer(minLength: 0)
                        Text(ForgeUnits.format(lower, unit))
                    }
                }
                .frame(maxHeight: .infinity)
                .font(ForgeType.label(10))
                .foregroundStyle(ForgeInk.secondary)
                .lineLimit(1)
                .padding(.vertical, 9)
                .accessibilityHidden(true)
                ForgePlot(values: values, companion: companion, lower: lower, upper: upper, cursor: cursor)
                    .accessibilityLabel("Waveform from \(ForgeUnits.format(lower, unit)) to \(ForgeUnits.format(upper, unit))")
            }
            .frame(height: 171)
            HStack {
                ForgeCap(text: "0 s")
                Spacer()
                ForgeCap(text: ForgeUnits.format(result.duration, "s"))
            }
            Slider(value: $cursor).accessibilityLabel("Signal cursor")
            HStack {
                ForgeReading(label: "Cursor time", value: ForgeUnits.format(Double(index) * result.step, "s"))
                ForgeReading(label: companion.isEmpty ? "At cursor" : "Channel A", value: ForgeUnits.format(values[index], unit), tone: ForgeInk.accent)
                if companion.indices.contains(index) {
                    ForgeReading(label: "Channel B", value: ForgeUnits.format(companion[index], unit), tone: ForgeInk.comparison)
                }
            }
        }
        .padding(14)
        .modifier(ForgeTile(fill: ForgeInk.deep))
    }

    private func meter(_ values: [Double], metrics: ForgeSignalMetrics, result: ForgeRun, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            ForgeCap(text: vm.probeBranch == nil ? "Voltage at end of sweep" : "Current at end of sweep")
            Text(ForgeUnits.format(values.last ?? 0, unit))
                .font(ForgeType.reading(42)).foregroundStyle(ForgeInk.accent)
                .minimumScaleFactor(0.6).lineLimit(1)
            HStack(spacing: 12) {
                ForgeReading(label: "Average", value: ForgeUnits.format(metrics.average, unit))
                ForgeReading(label: "True RMS", value: ForgeUnits.format(metrics.rms, unit))
                ForgeReading(label: "Time", value: ForgeUnits.format(result.duration, "s"))
            }
        }
        .padding(17)
        .modifier(ForgeTile(fill: ForgeInk.deep))
    }

    private func analysis(_ metrics: ForgeSignalMetrics, result: ForgeRun, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeCap(text: "Signal analysis", color: ForgeInk.signal)
            HStack {
                ForgeReading(label: "Peak-to-peak", value: ForgeUnits.format(metrics.maximum - metrics.minimum, unit), tone: ForgeInk.accent)
                ForgeReading(label: "Frequency", value: metrics.frequency.map { ForgeUnits.format($0, "Hz") } ?? "Undetected")
            }
            Divider().overlay(ForgeInk.line)
            HStack {
                ForgeReading(label: "Minimum", value: ForgeUnits.format(metrics.minimum, unit))
                ForgeReading(label: "Maximum", value: ForgeUnits.format(metrics.maximum, unit))
            }
            HStack {
                ForgeReading(label: "True RMS", value: ForgeUnits.format(metrics.rms, unit))
                ForgeReading(label: "Sample rate", value: ForgeUnits.format(1 / result.step, "Hz"))
            }
            Text("Frequency is estimated from repeated rising crossings of the signal midpoint.")
                .font(.caption).foregroundStyle(ForgeInk.secondary)
        }
        .padding(14)
        .modifier(ForgeTile())
    }

    private func power(_ result: ForgeRun) -> some View {
        let delivered = -result.power.values.filter { $0 < 0 }.reduce(0, +)
        let absorbed = result.power.values.filter { $0 > 0 }.reduce(0, +)
        return VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Power budget", subtitle: "Signed average over the simulation window.")
            HStack {
                ForgeReading(label: "Delivered", value: ForgeUnits.format(delivered, "W"), tone: ForgeInk.accent)
                ForgeReading(label: "Absorbed", value: ForgeUnits.format(absorbed, "W"))
            }
            HStack {
                ForgeReading(label: "Delivered energy", value: ForgeUnits.format(delivered * result.duration, "J"))
                ForgeReading(label: "Absorbed energy", value: ForgeUnits.format(absorbed * result.duration, "J"))
            }
            ForEach(vm.design.parts.filter { $0.family != .ground }) { part in
                Divider().overlay(ForgeInk.line)
                HStack {
                    ForgeSheetRow(title: part.name, detail: part.family.title, icon: part.family.icon, tone: ForgeInk.mark(part.family))
                    Text(ForgeUnits.format(result.power[part.id] ?? 0, "W"))
                        .font(ForgeType.reading(13)).foregroundStyle(ForgeInk.text)
                }
            }
        }
        .padding(15).modifier(ForgeTile())
    }
}

private struct ForgePlot: View {
    let values: [Double]
    let companion: [Double]
    let lower: Double
    let upper: Double
    let cursor: Double

    var body: some View {
        Canvas { context, size in
            var grid = Path()
            for i in 0...8 {
                let x = CGFloat(i) * size.width / 8
                grid.move(to: .init(x: x, y: 0)); grid.addLine(to: .init(x: x, y: size.height))
            }
            for i in 0...5 {
                let y = CGFloat(i) * size.height / 5
                grid.move(to: .init(x: 0, y: y)); grid.addLine(to: .init(x: size.width, y: y))
            }
            context.stroke(grid, with: .color(ForgeInk.grid.opacity(0.55)), lineWidth: 0.75)
            let delta = max(1e-10, upper - lower)
            func y(_ value: Double) -> CGFloat {
                if upper == lower { return size.height / 2 }
                return size.height * (0.91 - 0.82 * (value - lower) / delta)
            }
            if lower < 0 && upper > 0 {
                let zero = y(0)
                var axis = Path()
                axis.move(to: .init(x: 0, y: zero)); axis.addLine(to: .init(x: size.width, y: zero))
                context.stroke(axis, with: .color(ForgeInk.secondary.opacity(0.6)), style: .init(lineWidth: 0.7, dash: [3, 4]))
            }
            let end = Double(max(1, values.count - 1))
            func waveform(_ values: [Double]) -> Path {
                var signal = Path()
                func point(_ index: Int) -> CGPoint {
                    .init(x: Double(index) / end * size.width, y: y(values[index]))
                }
                if !values.isEmpty {
                    signal.move(to: point(0))
                    let bucketSize = max(1, values.count / max(1, Int(size.width)))
                    if bucketSize == 1 {
                        for index in values.indices.dropFirst() { signal.addLine(to: point(index)) }
                    } else {
                        for start in stride(from: 0, to: values.count, by: bucketSize) {
                            let stop = min(values.count, start + bucketSize)
                            var low = start, high = start
                            for index in (start + 1)..<stop {
                                if values[index] < values[low] { low = index }
                                if values[index] > values[high] { high = index }
                            }
                            signal.addLine(to: point(min(low, high)))
                            if low != high { signal.addLine(to: point(max(low, high))) }
                        }
                        signal.addLine(to: point(values.count - 1))
                    }
                }
                return signal
            }
            let signal = waveform(values)
            context.stroke(signal, with: .color(ForgeInk.signal.opacity(0.18)), style: .init(lineWidth: 7, lineJoin: .round))
            if companion.count == values.count {
                context.stroke(waveform(companion), with: .color(ForgeInk.comparison),
                               style: .init(lineWidth: 1.65, lineJoin: .round, dash: [4, 3]))
            }
            context.stroke(signal, with: .color(ForgeInk.accent), style: .init(lineWidth: 1.9, lineJoin: .round))
            if !values.isEmpty {
                let index = Int((end * cursor).rounded()), x = size.width * CGFloat(Double(index) / end)
                let y = y(values[min(index, values.count - 1)])
                var indicator = Path()
                indicator.move(to: .init(x: x, y: 0)); indicator.addLine(to: .init(x: x, y: size.height))
                context.stroke(indicator, with: .color(ForgeInk.amber), style: .init(lineWidth: 1, dash: [4, 4]))
                context.fill(Path(ellipseIn: .init(x: x - 3, y: y - 3, width: 6, height: 6)), with: .color(ForgeInk.amber))
            }
        }
        .padding(2)
        .background {
            RoundedRectangle(cornerRadius: 9)
                .fill(ForgeInk.base)
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(ForgeInk.line) }
        }
        .clipShape(.rect(cornerRadius: 9))
        .accessibilityElement()
    }
}

struct ForgeBoardStation: View {
    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    ForgeWordmark()
                    Spacer()
                    ForgeIconKey(icon: "list.bullet.clipboard", label: "Board checks") { bridge.open(.boardChecks) }
                    ForgeIconKey(icon: "square.and.arrow.up", label: "Export board") { bridge.open(.exports) }
                }
                ForgeHeading(title: "Copper layout", context: vm.design.title, icon: "cpu")
                ForgeMetricsStrip(readings: [
                    .init(label: "Pads", value: String(vm.topology.index.count)),
                    .init(label: "Traces", value: String(vm.design.board.traces.count)),
                    .init(label: "Unrouted", value: String(vm.missingRoutes.count),
                          tone: vm.missingRoutes.isEmpty ? ForgeInk.text : ForgeInk.amber)
                ])
                ForgeModeSelector(label: "Active copper layer", modes: ForgeLayer.allCases, selection: $vm.layer,
                                  title: { $0.rawValue }, marker: ForgeInk.copper)
                VStack(spacing: 0) {
                    HStack {
                        ForgeCap(text: "Board canvas")
                        Spacer()
                        if let id = vm.boardFocus, let part = vm.design.lookup[id], part.family != .ground {
                            Button {
                                vm.rotateFootprint(id)
                            } label: {
                                Image(systemName: "rotate.right").padding(6)
                            }
                            .foregroundStyle(ForgeInk.amber)
                            .accessibilityLabel("Rotate selected footprint")
                        }
                        ForgeZoomControl(zoom: $vm.boardZoom)
                        Menu {
                            ForEach([2.0, 4, 6, 8], id: \.self) { width in
                                Button(ForgeUnits.number(width / 8) + " mm") { vm.traceWidth = width }
                            }
                        } label: {
                            Label(ForgeUnits.number(vm.traceWidth / 8) + " mm", systemImage: "line.3.horizontal.decrease")
                                .font(.caption.weight(.semibold)).foregroundStyle(ForgeInk.text).padding(6)
                        }
                        .accessibilityLabel("Trace width, \(ForgeUnits.number(vm.traceWidth / 8)) millimeters")
                    }.padding(.horizontal, 12).padding(.vertical, 5)
                    ForgeRule()
                    ForgeCanvas(vm: vm, board: true) { _ in }
                    ForgeRule()
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: "point.bottomleft.forward.to.point.topright.scurvepath").foregroundStyle(ForgeInk.amber)
                        Text(vm.placing ? "Drag a footprint. Moving it clears its attached traces." :
                                vm.status ?? "Select a pad to start a trace. Tap the grid to add bends.")
                            .foregroundStyle(ForgeInk.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }.font(.caption).padding(11).frame(minHeight: 39, alignment: .leading)
                }
                .modifier(ForgeTile()).clipShape(.rect(cornerRadius: ForgeSpacing.corner))
                HStack(spacing: 8) {
                    if vm.routeTarget != nil {
                        Button { vm.completeSuggestedRoute() } label: {
                            Label("Connect pads", systemImage: "point.3.connected.trianglepath.dotted")
                        }.buttonStyle(ForgeActionStyle(primary: true))
                    } else if vm.missingRoutes.isEmpty {
                        Button { bridge.open(.boardChecks) } label: { Label("Check board", systemImage: "checkmark.shield") }
                            .buttonStyle(ForgeActionStyle(primary: true))
                    } else {
                        Button { vm.armNextRoute() } label: { Label("Next connection", systemImage: "arrow.right") }
                            .buttonStyle(ForgeActionStyle(primary: true))
                    }
                    if vm.routeStart != nil {
                        ForgeIconKey(icon: "xmark", label: "Cancel route") { vm.cancelRoute(); vm.status = nil }
                    }
                    ForgeIconKey(icon: "arrow.up.and.down.and.arrow.left.and.right", label: "Place footprints", active: vm.placing) {
                        vm.placing.toggle()
                        vm.cancelRoute()
                    }
                    ForgeIconKey(icon: "arrow.uturn.backward", label: "Undo board edit") { vm.undo() }
                        .disabled(!vm.canUndo).opacity(vm.canUndo ? 1 : 0.45)
                }
            }
            .padding(.horizontal, ForgeSpacing.page)
            .padding(.vertical, 9)
            .padding(.bottom, 17)
        }
    }
}

struct ForgeSettingsStation: View {
    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                ForgeWordmark()
                ForgeHeading(title: "Settings", icon: "gearshape")
                VStack(alignment: .leading, spacing: 7) {
                    ForgeCap(text: "Workbench", color: ForgeInk.secondary)
                        .padding(.bottom, 3)
                    Toggle(isOn: $vm.showGrid) {
                        Label("Show canvas grid", systemImage: "grid")
                    }
                    .tint(ForgeInk.primaryTop)
                    .frame(minHeight: 40)
                    ForgeRule()
                    Toggle(isOn: $vm.haptics) {
                        Label("Haptic feedback", systemImage: "waveform.path")
                    }
                    .tint(ForgeInk.primaryTop)
                    .frame(minHeight: 40)
                    ForgeRule()
                    HStack {
                        Label("Simulation resolution", systemImage: "speedometer")
                        Spacer(minLength: 0)
                        Picker("Simulation resolution", selection: $vm.resolution) {
                            ForEach([256, 768, 1536, 3072], id: \.self) { Text("\($0) samples").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }
                    .frame(minHeight: 40)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ForgeInk.text)
                .padding(14)
                .modifier(ForgeTile())

                VStack(alignment: .leading, spacing: 4) {
                    ForgeCap(text: "Reference & support", color: ForgeInk.secondary)
                        .padding(.bottom, 5)
                    entry("Workbench guide", "book") { bridge.open(.guide) }
                    entry("Replay onboarding", "rectangle.on.rectangle.angled") { bridge.open(.onboarding) }
                    entry("Hosted reference", "server.rack") { bridge.open(.service) }
                    ForgeRule().padding(.vertical, 3)
                    if let privacy = URL(string: VoltarcTrustPins.userTrust) {
                        Link(destination: privacy) { settingsRow("Privacy website", "safari", external: true) }
                        Link(destination: privacy) { settingsRow("Contact", "envelope", external: true) }
                    }
                    entry("Rate App", "star") { requestReview() }
                }
                .padding(14)
                .modifier(ForgeTile())
            }
            .padding(.horizontal, ForgeSpacing.page)
            .padding(.vertical, 13)
        }
    }

    private func entry(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { settingsRow(title, icon) }
    }

    private func settingsRow(_ title: String, _ icon: String, external: Bool = false) -> some View {
        HStack(spacing: 8) {
            ForgeSheetRow(title: title, detail: nil, icon: icon)
            Image(systemName: external ? "arrow.up.right" : "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ForgeInk.secondary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

private struct ForgeSpectrumPanel: View {
    let values: [Double]
    let step: Double
    let unit: String
    @State private var fullBand = false

    var body: some View {
        let spectrum = ForgeSpectrum(values, step: step)
        let upperBin = fullBand ? spectrum.magnitudes.count - 1 :
            min(spectrum.magnitudes.count - 1, max(12, (spectrum.peak ?? 0) * 6))
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ForgeCap(text: "Amplitude spectrum", color: ForgeInk.comparison)
                Spacer()
                Button(fullBand ? "Focus peak" : "Full band") { fullBand.toggle() }
                    .font(.caption.weight(.semibold)).foregroundStyle(ForgeInk.comparison)
                    .frame(minHeight: 32)
            }
            Canvas { context, size in
                var grid = Path()
                for tick in 0...4 {
                    let y = Double(tick) * size.height / 4
                    grid.move(to: .init(x: 0, y: y))
                    grid.addLine(to: .init(x: size.width, y: y))
                }
                context.stroke(grid, with: .color(ForgeInk.grid.opacity(0.65)), lineWidth: 0.8)
                guard upperBin > 0, let peak = spectrum.peak else { return }
                let amplitude = spectrum.magnitudes[peak]
                guard amplitude > 0 else { return }
                let step = max(1, upperBin / max(1, Int(size.width / 2)))
                let width = max(1, size.width / Double(upperBin) * Double(step) * 0.68)
                var bars = Path()
                for start in stride(from: 1, through: upperBin, by: step) {
                    let end = min(start + step - 1, upperBin)
                    let index = (start...end).max { spectrum.magnitudes[$0] < spectrum.magnitudes[$1] } ?? start
                    let height = spectrum.magnitudes[index] / amplitude * (size.height - 4)
                    let x = Double(index) / Double(upperBin) * (size.width - width)
                    bars.addRect(.init(x: x, y: size.height - height, width: width, height: height))
                }
                context.fill(bars, with: .color(ForgeInk.comparison))
            }
            .frame(height: 70)
            .accessibilityHidden(true)
            HStack {
                ForgeCap(text: "0 Hz")
                Spacer()
                ForgeCap(text: ForgeUnits.format(Double(max(0, upperBin)) * spectrum.binWidth, "Hz"))
            }
            HStack {
                if let peak = spectrum.peak {
                    ForgeReading(label: "Strongest bin", value: ForgeUnits.format(Double(peak) * spectrum.binWidth, "Hz"))
                    ForgeReading(label: "Amplitude", value: ForgeUnits.format(spectrum.magnitudes[peak], unit), tone: ForgeInk.comparison)
                } else {
                    Text("No AC content in this capture.").foregroundStyle(ForgeInk.secondary).font(.caption)
                }
            }
        }
        .padding(13)
        .modifier(ForgeTile(fill: ForgeInk.deep))
    }
}

private struct ForgeOhmmeter: View {
    let design: ForgeDesign
    let nets: [ForgeNet]
    @State private var positive: Int?
    @State private var negative: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForgeSheetHeader(title: "Resistance & continuity",
                             subtitle: "DC model with ideal sources and inductors shorted. Capacitors and semiconductor models are open.")
            if nets.isEmpty {
                Text("Add components to select measurement points.").font(.subheadline).foregroundStyle(ForgeInk.secondary)
            } else {
                Picker("Positive lead", selection: $positive) { choices }
                    .accessibilityIdentifier("resistancePositive")
                Picker("Negative lead", selection: $negative) { choices }
                    .accessibilityIdentifier("resistanceNegative")
                if let positive, let negative {
                    let measurement = ForgeSolver.resistance(design, between: positive, and: negative)
                    switch measurement {
                    case .open:
                        ForgeReading(label: "Resistance", value: "Open circuit", tone: ForgeInk.amber)
                    case .ohms(let value):
                        HStack {
                            ForgeReading(label: "Resistance", value: ForgeUnits.format(value, "Ω"), tone: ForgeInk.accent)
                            ForgeReading(label: "Continuity ≤ 50 Ω", value: value <= 50 ? "Pass" : "Above limit")
                        }
                    case .unavailable:
                        ForgeReading(label: "Resistance", value: "Unavailable", tone: ForgeInk.amber)
                    }
                } else {
                    Text("Select both leads to measure.").font(.subheadline).foregroundStyle(ForgeInk.secondary)
                }
            }
        }
        .padding(15).modifier(ForgeTile())
        .onChange(of: nets.map(\.label)) { _, _ in positive = nil; negative = nil }
    }

    private var choices: some View {
        Group {
            Text("Choose a net").tag(Int?.none)
            ForEach(nets) { net in Text(net.label).tag(Optional(net.id)) }
        }
    }
}
