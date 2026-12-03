import UniformTypeIdentifiers
import SwiftUI

struct ForgePanelHost: View {
    let panel: ForgePanel
    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge
    let run: () -> Void
    let share: (ForgeExport) -> Void
    let importProject: () -> Void

    var body: some View {
        ZStack {
            ForgeBackdrop()
            if panel == .onboarding {
                ForgePiloting { bridge.panel = nil }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        ForgeWordmark()
                        Spacer()
                        Button("Done") { bridge.panel = nil }.buttonStyle(ForgeActionStyle())
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) { content }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 15)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .padding(.horizontal, ForgeSpacing.page)
                .padding(.top, 23)
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch panel {
        case .projects: ForgeProjectPanel(vm: vm, bridge: bridge, importProject: importProject)
        case .library: ForgeLibraryPanel(vm: vm, bridge: bridge)
        case .part:
            if let part = vm.selectedPart { ForgePartPanel(part: part, vm: vm, bridge: bridge, run: run).id(part.id) }
            else { ForgeSheetHeader(title: "Component removed") }
        case .connections: connections
        case .checks: issues(vm.topology.issues, board: false)
        case .boardChecks: boardReview
        case .nets: probes
        case .exports: exports
        case .setup: ForgeSetupPanel(vm: vm, bridge: bridge, run: run)
        case .guide: guide
        case .about: about
        case .privacy: privacy
        case .service: ForgeServicePanel()
        case .onboarding: EmptyView()
        }
    }

    private var connections: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Wires & nets", subtitle: "Remove individual wires or probe a connected node.")
            if vm.design.wires.isEmpty { Text("No wires yet. Tap two terminals on the bench.").foregroundStyle(ForgeInk.secondary) }
            ForEach(vm.design.wires) { wire in
                HStack {
                    let title = "\(vm.design.pinName(wire.a)) → \(vm.design.pinName(wire.b))"
                    ForgeSheetRow(title: title, detail: nil, icon: "line.diagonal")
                    ForgeIconKey(icon: "trash", label: "Remove wire \(title)") { vm.removeWire(wire.id) }
                }.padding(8).modifier(ForgeTile())
            }
            ForEach(vm.topology.nets) { net in
                Button {
                    vm.probeNet = net.id
                    vm.probeBranch = nil
                    if vm.result != nil { bridge.navigate(.instruments) } else { run() }
                } label: {
                    ForgeSheetRow(title: net.label, detail: net.pins.map(vm.design.pinName).joined(separator: ", "), icon: "scope")
                        .padding(9).modifier(ForgeTile())
                }
            }
        }
    }

    private func issues(_ entries: [ForgeIssue], board: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: board ? "Board checks" : "Connection checks",
                             subtitle: board ? "Inspect copper clearance, footprints, edges and routing." :
                                "Inspect ground references, disconnected terminals and floating nets.")
            if entries.isEmpty {
                ForgeSheetRow(title: "No issues found", detail: nil, icon: "checkmark.shield", tone: ForgeInk.accent)
                    .padding(10).modifier(ForgeTile())
            }
            ForEach(entries) { issue in
                ForgeSheetRow(title: issue.message, detail: issue.severity.rawValue,
                              icon: issue.severity == .error ? "xmark.circle" : "exclamationmark.triangle",
                              tone: issue.severity == .error ? ForgeInk.coral : ForgeInk.amber)
                    .padding(9).modifier(ForgeTile())
            }
        }
    }

    private var boardReview: some View {
        VStack(alignment: .leading, spacing: 12) {
            issues(ForgeRouting.inspect(vm.design), board: true)
            if vm.errors > 0 {
                Button("Check schematic connections", systemImage: "checkmark.shield") { bridge.open(.checks) }
                    .buttonStyle(ForgeActionStyle())
            }
            if !vm.design.board.traces.isEmpty { ForgeCap(text: "Copper traces") }
            ForEach(vm.design.board.traces) { trace in
                let label = "\(vm.design.pinName(trace.a)) → \(vm.design.pinName(trace.b))"
                HStack {
                    ForgeSheetRow(title: label, detail: trace.layer.rawValue, icon: "line.diagonal",
                                  tone: ForgeInk.copper(trace.layer))
                    ForgeIconKey(icon: "trash", label: "Remove trace \(label)") { vm.removeTrace(trace.id) }
                }.padding(8).modifier(ForgeTile())
            }
        }
    }

    private var probes: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Select probe", subtitle: "Channels A and B share a voltage reference. Current probes measure one branch.")
            Picker("Voltage reference", selection: $vm.referenceNet) {
                ForEach(vm.topology.nets) { net in Text(net.label).tag(net.id) }
            }
            .padding(8).modifier(ForgeTile())
            .accessibilityIdentifier("probeReference")
            Picker("Channel B voltage", selection: $vm.companionNet) {
                Text("Off").tag(Int?.none)
                ForEach(vm.topology.nets) { net in Text(net.label).tag(Optional(net.id)) }
            }
            .padding(8).modifier(ForgeTile())
            .accessibilityIdentifier("probeCompanion")
            ForgeCap(text: "Channel A · Voltage")
            ForEach(vm.topology.nets) { net in
                Button {
                    vm.probeNet = net.id
                    vm.probeBranch = nil
                    bridge.panel = nil
                } label: {
                    ForgeSheetRow(title: net.label, detail: net.pins.map(vm.design.pinName).joined(separator: ", "), icon: "v.circle",
                                  tone: vm.probeNet == net.id ? ForgeInk.accent : ForgeInk.signal)
                        .padding(8).modifier(ForgeTile())
                }
            }
            ForgeCap(text: "Branch current")
            ForEach(vm.design.parts.filter { $0.family != .ground }) { part in
                Button {
                    vm.probeNet = nil
                    vm.probeBranch = part.id
                    bridge.panel = nil
                } label: {
                    ForgeSheetRow(title: "\(part.name) · \(part.family.title)", detail: nil, icon: "a.circle",
                                  tone: vm.probeBranch == part.id ? ForgeInk.accent : ForgeInk.signal)
                        .padding(8).modifier(ForgeTile())
                }
            }
        }
    }

    private var exports: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Export", subtitle: "Save a project, connection list or instrument reading to Files.")
            Button {
                do { share(try ForgeFiles.design(vm.design)) } catch { bridge.report = error.localizedDescription }
            } label: {
                ForgeSheetRow(title: "Circuit project", detail: "Editable JSON with schematic and board", icon: "doc")
                    .padding(9).modifier(ForgeTile())
            }
            snapshotButton(board: false)
            if !vm.design.parts.isEmpty { snapshotButton(board: true) }
            exportRow(ForgeFiles.netlist(vm.design), description: "CSV · pins and electrical nets", icon: "point.3.connected.trianglepath.dotted")
            exportRow(ForgeFiles.bill(vm.design), description: "CSV · components and parameter values", icon: "list.bullet")
            if !vm.design.board.traces.isEmpty {
                exportRow(ForgeFiles.copper(vm.design), description: "CSV · layer, width and vertices in millimeters", icon: "cpu")
            }
            if !vm.design.parts.isEmpty {
                let ready = ForgeFabrication.ready(vm.design)
                Button {
                    if ready {
                        do { share(try ForgeFiles.fabrication(vm.design)) }
                        catch { bridge.report = error.localizedDescription }
                    } else {
                        bridge.open(.boardChecks)
                    }
                } label: {
                    ForgeSheetRow(title: "Fabrication files",
                                  detail: ready ? "ZIP · Gerber layers and plated drill" : "Open board checks before fabrication",
                                  icon: "shippingbox")
                    .padding(9).modifier(ForgeTile())
                }
            }
            if let run = vm.result, !vm.signal.isEmpty {
                exportRow(ForgeFiles.waveform(vm.signal, companion: vm.companionSignal, step: run.step,
                                               unit: vm.probeBranch == nil ? "V" : "A"),
                          description: "CSV · time and probe samples", icon: "waveform.path")
            }
        }
    }

    private func snapshotButton(board: Bool) -> some View {
        let title = board ? "Board image" : "Schematic image"
        return Button {
            let drawing = ForgeCanvas(vm: vm, board: board, forExport: true, inspect: { _ in })
                .frame(width: 640, height: 640 * 320 / 420)
            let renderer = ImageRenderer(content: drawing)
            renderer.scale = 2
            if let png = renderer.uiImage?.pngData() {
                share(.init(title: title, file: .init(png), type: .png,
                            name: board ? "CircuitForge Board" : "CircuitForge Schematic"))
            } else {
                bridge.report = "The drawing could not be rendered."
            }
        } label: {
            ForgeSheetRow(title: title, detail: "PNG · workspace drawing", icon: "photo")
                .padding(9).modifier(ForgeTile())
        }
    }

    private func exportRow(_ item: ForgeExport, description: String, icon: String) -> some View {
        Button { share(item) } label: {
            ForgeSheetRow(title: item.title, detail: description, icon: icon).padding(9).modifier(ForgeTile())
        }
    }

    private var guide: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Workbench guide")
            guideCard("Build", "Place a part and tap its symbol to set values. Enable Move components to drag it. Tap two terminals to make a wire. All ground symbols share the zero-volt reference.", "point.topleft.down.to.point.bottomright.curvepath")
            guideCard("Measure", "Use Check connections, then Run simulation. Scope captures one selected net voltage or signed branch current. The analyzer estimates frequency from rising midpoint crossings. A longer capture can reveal slower periods.", "waveform.path")
            guideCard("Route", "Place footprints, choose a copper layer and width, then tap a pad and grid bends before connecting to a pad on the same net. Board checks list overlaps, spacing and missing routes. A passing layout can export Gerber copper, solder mask, the edge profile and a plated drill file.", "cpu")
            guideCard("Exchange", "Export editable JSON, drawings as PNG or data as CSV from the workbench. Use Projects → Import JSON to reopen a CircuitForge project.", "square.and.arrow.up")
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForgeSheetHeader(title: "About CircuitForge", subtitle: "A pocket schematic and signal workbench.")
            ForgeEmblem().frame(width: 65, height: 65)
            guideCard("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")",
                      "Build and measure small analog and logic circuits on iPhone. The simulator uses ideal sources, backward-Euler integration, and behavioral gates. The 52.5 × 40 mm board uses two copper layers and generic through-hole patterns with 0.8 mm plated holes.", "info.circle")
            guideCard("Local-first projects", "The bench, instruments and board run on the device. Projects and settings are saved locally.", "internaldrive")
        }
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Privacy policy")
            guideCard("On-device storage", "CircuitForge collects no personal data and uses no tracking, advertising or analytics. Projects and preferences stay in app storage. Delete a project from Projects or remove the app to clear its local data.", "lock")
            guideCard("Optional connections", "When you open a website link or fetch the hosted reference, the destination receives the connection details needed to respond. Hosted reference requests contain no circuit data. Files are shared only when you choose to export.", "network")
        }
    }

    private func guideCard(_ title: String, _ detail: String, _ icon: String) -> some View {
        ForgeSheetRow(title: title, detail: detail, icon: icon)
            .padding(12).modifier(ForgeTile())
    }
}
