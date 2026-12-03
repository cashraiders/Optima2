import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var vm: ForgeWorkbench
    @State private var bridge: ForgeBridge
    @State private var export: ForgeExport?
    @State private var exporting = false
    @State private var importing = false
    @State private var pendingFile: FileAction?

    private enum FileAction {
        case export(ForgeExport), importDesign
    }

    init() {
        let workbench = ForgeWorkbench()
        _vm = State(initialValue: workbench)
        _bridge = State(initialValue: ForgeBridge(showOnboarding: !workbench.hasOnboarded))
    }

    var body: some View {
        @Bindable var routing = bridge
        ZStack {
            ForgeBackdrop()
            if bridge.onboarding {
                ForgePiloting { vm.completeOnboarding(); bridge.onboarding = false }
            } else {
                TabView(selection: $routing.station) {
                    Group {
                        if vm.hasActiveProject { ForgeBenchStation(vm: vm, bridge: bridge, run: run) }
                        else { ForgeEmptyVault(title: "Circuit bench", icon: "point.3.connected.trianglepath.dotted", bridge: bridge) }
                    }
                        .background { ForgeBackdrop() }
                        .tabItem { Label("Bench", systemImage: "square.grid.2x2") }
                        .tag(ForgeStation.bench)
                    Group {
                        if vm.hasActiveProject { ForgeScopeStation(vm: vm, bridge: bridge, run: run) }
                        else { ForgeEmptyVault(title: "Signal desk", icon: "waveform.path", bridge: bridge) }
                    }
                        .background { ForgeBackdrop() }
                        .tabItem { Label("Scope", systemImage: "waveform.path") }
                        .tag(ForgeStation.instruments)
                    Group {
                        if vm.hasActiveProject { ForgeBoardStation(vm: vm, bridge: bridge) }
                        else { ForgeEmptyVault(title: "Copper layout", icon: "cpu", bridge: bridge) }
                    }
                        .background { ForgeBackdrop() }
                        .tabItem { Label("Board", systemImage: "cpu") }
                        .tag(ForgeStation.board)
                    ForgeSettingsStation(vm: vm, bridge: bridge)
                        .background { ForgeBackdrop() }
                        .tabItem { Label("Settings", systemImage: "gearshape") }
                        .tag(ForgeStation.settings)
                }
                .toolbarBackground(ForgeInk.deep, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
            }
        }
        .preferredColorScheme(.dark)
        .tint(ForgeInk.accent)
        .foregroundStyle(ForgeInk.text)
        .sensoryFeedback(.selection, trigger: vm.status) { _, next in vm.haptics && next != nil }
        .onChange(of: bridge.station) { _, _ in vm.status = nil }
        .sheet(item: $routing.panel, onDismiss: presentPendingFile) { panel in
            ForgePanelHost(panel: panel, vm: vm, bridge: bridge, run: run, share: presentExport, importProject: {
                pendingFile = .importDesign
                bridge.panel = nil
            })
            .presentationDragIndicator(.visible)
        }
        .fileExporter(isPresented: $exporting, document: export?.file,
                      contentType: export?.type ?? .json, defaultFilename: export?.name) { result in
            if case let .failure(error) = result { bridge.report = error.localizedDescription }
            export = nil
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let project = try ForgeFiles.decode(result.get())
                guard vm.insert(project) else { bridge.report = "The vault holds up to 50 designs."; return }
                bridge.navigate(.bench)
            } catch {
                bridge.report = error.localizedDescription
            }
        }
        .alert("CircuitForge", isPresented: Binding(get: { bridge.report != nil }, set: { if !$0 { bridge.report = nil } })) {
            Button("OK") { bridge.report = nil }
        } message: {
            Text(bridge.report ?? "")
        }
    }

    private func run() {
        if vm.running {
            vm.stopRun()
            return
        }
        if vm.errors > 0 {
            bridge.open(.checks)
            return
        }
        bridge.panel = nil
        Task {
            do {
                if try await vm.simulate() { bridge.navigate(.instruments) }
            } catch is CancellationError {
                return
            } catch {
                bridge.report = error.localizedDescription
            }
        }
    }

    private func presentExport(_ item: ForgeExport) {
        pendingFile = .export(item)
        bridge.panel = nil
    }

    private func presentPendingFile() {
        defer { pendingFile = nil }
        switch pendingFile {
        case .export(let item):
            export = item
            exporting = true
        case .importDesign:
            importing = true
        case nil:
            break
        }
    }
}
