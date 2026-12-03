import SwiftUI

struct ForgeProjectPanel: View {
    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge
    let importProject: () -> Void
    @State private var name = ""
    @State private var renaming = false
    @State private var projectError: String?
    @State private var deleting: ForgeDesign?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "Project vault", subtitle: "Create a blank circuit or import your own project file.")
            HStack {
                ForgeTextEntry(label: "New project name", text: $name)
                Button {
                    if vm.create(title: cleaned) { bridge.navigate(.bench) }
                    else { projectError = "The vault holds up to 50 designs." }
                } label: { Label("New", systemImage: "plus") }
                    .buttonStyle(ForgeActionStyle())
                    .disabled(cleaned.isEmpty)
                    .opacity(cleaned.isEmpty ? 0.45 : 1)
            }
            if let projectError { Text(projectError).font(.caption).foregroundStyle(ForgeInk.coral) }
            Button(action: importProject) {
                Label("Import JSON", systemImage: "square.and.arrow.down")
            }.buttonStyle(ForgeActionStyle())
            ForgeCap(text: "Saved designs", color: ForgeInk.signal)
            if vm.designs.isEmpty {
                Text("No projects yet. Name a new circuit or choose a JSON file.")
                    .font(.subheadline).foregroundStyle(ForgeInk.secondary)
            }
            ForEach(vm.designs) { design in
                HStack(spacing: 6) {
                    Button {
                        vm.switchProject(design.id)
                        bridge.navigate(.bench)
                    } label: {
                        ForgeSheetRow(title: design.title, detail: "\(design.parts.count) components", icon: design.id == vm.design.id ? "checkmark.circle" : "square.stack")
                    }
                    Menu {
                        Button("Rename", systemImage: "pencil") {
                            vm.switchProject(design.id)
                            name = design.title
                            renaming = true
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) { deleting = design }
                    } label: {
                        Image(systemName: "ellipsis.circle").font(.title3).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Manage \(design.title)")
                }
                .padding(8).modifier(ForgeTile())
            }

        }
        .alert("Rename project", isPresented: $renaming) {
            TextField("Project name", text: $name)
            Button("Cancel", role: .cancel) { name = "" }
            Button("Save") { vm.rename(cleaned); name = "" }.disabled(cleaned.isEmpty)
        }
        .confirmationDialog("Delete \(deleting?.title ?? "project")?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), titleVisibility: .visible) {
            Button("Delete project", role: .destructive) {
                if let id = deleting?.id { vm.deleteProject(id) }
                deleting = nil
            }
        }
    }

    private var cleaned: String { String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64)) }
}

struct ForgeLibraryPanel: View {
    let vm: ForgeWorkbench
    let bridge: ForgeBridge
    @State private var shelf: ForgeShelf = .all
    @State private var family: ForgeFamily?
    @State private var query = ""
    @State private var fields: [String] = []
    @State private var vertical = false
    @State private var error: String?
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let family {
                Button {
                    self.family = nil
                    query = ""
                } label: {
                    Label("All components", systemImage: "chevron.left")
                }.buttonStyle(ForgeActionStyle())
                ForgeSheetHeader(title: family.title, subtitle: family.note)
                ForgeParameterFields(family: family, fields: $fields)
                if !family.isChip && family != .ground {
                    Toggle("Vertical orientation", isOn: $vertical)
                        .padding(10).modifier(ForgeTile())
                }
                if let error { Text(error).font(.caption).foregroundStyle(ForgeInk.coral) }
                let values = ForgeUnits.validated(fields, for: family, locale: locale)
                Button {
                    guard let values else { return }
                    if vm.preparePart(.init(family: family, values: values, vertical: vertical)) {
                        bridge.panel = nil
                    } else {
                        error = "The workbench holds up to \(ForgeDesign.partLimit) components."
                    }
                } label: {
                    Label("Place on canvas", systemImage: "plus")
                }.buttonStyle(ForgeActionStyle(primary: true))
                    .disabled(values == nil).opacity(values == nil ? 0.45 : 1)
                let presets = ForgeReference.stock[family] ?? []
                if !presets.isEmpty {
                    ForgeTextEntry(label: "Filter presets", text: $query, icon: "magnifyingglass")
                        .keyboardType(.default)
                    let filtered = presets.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
                    ForgeCap(text: "\(filtered.count) matching presets", color: ForgeInk.signal)
                    if filtered.isEmpty { Text("No matching values. Try another filter.").foregroundStyle(ForgeInk.secondary) }
                    LazyVStack(spacing: 6) {
                        ForEach(filtered) { item in
                            Button {
                                fields = item.values.map(ForgeUnits.editable)
                                query = ""
                            } label: {
                                HStack {
                                    Text(item.title).font(ForgeType.reading(13))
                                    Spacer()
                                    Image(systemName: "arrow.up.left").foregroundStyle(ForgeInk.signal)
                                }.padding(12).frame(minHeight: 44).modifier(ForgeTile())
                            }
                                .accessibilityLabel("Use parameters \(item.title)")
                        }
                    }
                }
            } else {
                ForgeSheetHeader(title: "Component library", subtitle: "\(ForgeReference.count) parameter presets across \(ForgeFamily.allCases.count) component families.")
                Picker("Component shelf", selection: $shelf) {
                    ForEach(ForgeShelf.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                ForgeTextEntry(label: "Find a component", text: $query, icon: "magnifyingglass")
                let matches = ForgeFamily.allCases.filter { candidate in
                    (shelf == .all || shelf == candidate.category) &&
                    (query.isEmpty || candidate.title.localizedCaseInsensitiveContains(query))
                }
                if matches.isEmpty { Text("No matching components. Try a different term or shelf.").foregroundStyle(ForgeInk.secondary) }
                ForEach(matches) { candidate in
                    Button {
                        family = candidate
                        fields = candidate.parameters.map { _ in "" }
                        vertical = false
                        query = ""
                        error = nil
                    } label: {
                        HStack {
                            ForgeSheetRow(title: candidate.title, detail: candidate.note, icon: candidate.icon,
                                          tone: ForgeInk.mark(candidate))
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(ForgeInk.secondary)
                        }.padding(8).modifier(ForgeTile())
                    }
                    .accessibilityIdentifier("family-\(candidate.rawValue)")
                }
            }
        }
    }

}

struct ForgeParameterFields: View {
    let family: ForgeFamily
    @Binding var fields: [String]
    @Environment(\.locale) private var locale

    var body: some View {
        ForEach(family.parameters.indices, id: \.self) { i in
            let parameter = family.parameters[i]
            VStack(alignment: .leading, spacing: 5) {
                ForgeCap(text: "\(parameter.name) (\(parameter.unit))", color: ForgeInk.signal)
                ForgeTextEntry(label: parameter.name, text: $fields[i])
                    .keyboardType(parameter.lower < 0 ? .numbersAndPunctuation : .decimalPad)
                if let value = ForgeUnits.parse(fields[i], locale: locale), parameter.accepts(value) {
                    Text(ForgeUnits.parameter(value, unit: parameter.unit)).font(.caption).foregroundStyle(ForgeInk.secondary)
                } else {
                    Text("Enter \(ForgeUnits.number(parameter.lower)) to \(ForgeUnits.number(parameter.upper)) \(parameter.unit).")
                        .font(.caption).foregroundStyle(fields[i].isEmpty ? ForgeInk.secondary : ForgeInk.coral)
                }
            }
        }
    }
}

struct ForgeTextEntry: View {
    let label: String
    @Binding var text: String
    var icon: String?
    @FocusState private var editing: Bool

    var body: some View {
        HStack(spacing: 8) {
            if let icon { Image(systemName: icon).foregroundStyle(ForgeInk.signal) }
            TextField(label, text: $text)
                .foregroundStyle(ForgeInk.text)
                .accessibilityLabel(label)
                .focused($editing)
            if editing {
                Button {
                    editing = false
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down").padding(8)
                }
                .foregroundStyle(ForgeInk.signal)
                .accessibilityLabel("Close keyboard")
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 12).frame(minHeight: 44)
        .background(ForgeInk.deep, in: .rect(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(ForgeInk.line).allowsHitTesting(false) }
    }
}

struct ForgePartPanel: View {
    let part: ForgePart
    let vm: ForgeWorkbench
    let bridge: ForgeBridge
    let run: () -> Void
    @State private var fields: [String]
    @State private var vertical: Bool
    @State private var confirmation = false
    @Environment(\.locale) private var locale

    init(part: ForgePart, vm: ForgeWorkbench, bridge: ForgeBridge, run: @escaping () -> Void) {
        self.part = part
        self.run = run
        self.vm = vm
        self.bridge = bridge
        _fields = State(initialValue: part.values.map(ForgeUnits.editable))
        _vertical = State(initialValue: part.vertical)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(title: "\(part.name) · \(part.family.title)", subtitle: part.family.note)
            ForgeParameterFields(family: part.family, fields: $fields)
            if !part.family.isChip && part.family != .ground {
                Toggle("Vertical orientation", isOn: $vertical)
                    .padding(10).modifier(ForgeTile())
            }
            Button("Save component") {
                guard let parsed else { return }
                vm.update(part.id, values: parsed, vertical: vertical)
                bridge.panel = nil
            }.buttonStyle(ForgeActionStyle(primary: true))
                .disabled(parsed == nil).opacity(parsed == nil ? 0.45 : 1)
            Menu {
                ForEach(part.family.pins.indices, id: \.self) { index in
                    Button("Probe " + part.family.pins[index]) {
                        vm.measure(part.pin(index))
                        if vm.result != nil { bridge.navigate(.instruments) } else { run() }
                    }
                }
            } label: {
                Label("Probe terminal", systemImage: "scope")
            }
            .buttonStyle(ForgeActionStyle())
            Button("Remove component", systemImage: "trash", role: .destructive) { confirmation = true }
                .buttonStyle(ForgeActionStyle())
        }
        .confirmationDialog("Remove \(part.name) and its wires and traces?", isPresented: $confirmation, titleVisibility: .visible) {
            Button("Remove component", role: .destructive) { vm.remove(part.id); bridge.panel = nil }
        }
    }

    private var parsed: [Double]? { ForgeUnits.validated(fields, for: part.family, locale: locale) }
}

struct ForgeSetupPanel: View {
    @Bindable var vm: ForgeWorkbench
    let bridge: ForgeBridge
    let run: () -> Void
    @State private var automatic: Bool
    @State private var window: String
    @State private var samples: Int

    init(vm: ForgeWorkbench, bridge: ForgeBridge, run: @escaping () -> Void) {
        self.vm = vm
        self.bridge = bridge
        self.run = run
        _automatic = State(initialValue: vm.duration == nil)
        _window = State(initialValue: ForgeUnits.editable(vm.estimatedDuration))
        _samples = State(initialValue: vm.resolution)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            ForgeSheetHeader(title: "Simulation setup", subtitle: "Configure the transient capture window and sample count.")
            Toggle("Automatic time window", isOn: $automatic).padding(10).modifier(ForgeTile())
            if automatic {
                ForgeReading(label: "Window", value: ForgeUnits.format(ForgeSolver.suggestedDuration(vm.design), "s"))
                    .padding(10).modifier(ForgeTile())
            } else {
                ForgeTextEntry(label: "Duration in seconds", text: $window).keyboardType(.numbersAndPunctuation)
                if measuredWindow == nil {
                    Text("Enter 0.000000001 to 100 seconds.").font(.caption).foregroundStyle(ForgeInk.coral)
                }
            }
            Picker("Samples", selection: $samples) {
                ForEach([256, 768, 1536, 3072], id: \.self) { Text("\($0) samples").tag($0) }
            }.pickerStyle(.segmented)
            if let time = automatic ? ForgeSolver.suggestedDuration(vm.design) : measuredWindow,
               let fastest = vm.design.parts.filter({ $0.family.isAC }).map({ $0.values[1] }).max(),
               Double(samples - 1) / time / fastest < 20 {
                Text("This window captures fewer than 20 samples per fastest cycle. Shorten the window or raise the sample count.")
                    .font(.caption).foregroundStyle(ForgeInk.amber)
            }
            Button("Apply setup") { apply(); bridge.panel = nil }.buttonStyle(ForgeActionStyle())
                .disabled(!valid).opacity(valid ? 1 : 0.45)
            Button("Apply and run", systemImage: "play.fill") { apply(); run() }.buttonStyle(ForgeActionStyle(primary: true))
                .disabled(!valid).opacity(valid ? 1 : 0.45)
        }
    }

    private var measuredWindow: Double? {
        guard let value = Double(window.replacingOccurrences(of: ",", with: ".")),
              value.isFinite, (1e-9...100).contains(value) else { return nil }
        return value
    }
    private var valid: Bool { automatic || measuredWindow != nil }
    private func apply() {
        vm.duration = automatic ? nil : measuredWindow
        vm.resolution = samples
    }
}

struct ForgeServicePanel: View {
    @State private var guides: [ForgeHostedGuide] = []
    @State private var fetching = false
    @State private var message: String?
    @State private var request: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForgeSheetHeader(
                title: "Hosted reference",
                subtitle: "Open bench notes from the CircuitForge reference service. Requests contain no project or circuit data."
            )
            ForgeSheetRow(title: "Service", detail: ForgeBenchService.homepage.host, icon: "globe")
                .padding(10)
                .modifier(ForgeTile())
            Button {
                if fetching { request?.cancel(); fetching = false; return }
                fetch()
            } label: {
                Label(fetching ? "Cancel request" : "Fetch bench notes", systemImage: fetching ? "stop.circle" : "arrow.down.circle")
            }.buttonStyle(ForgeActionStyle(primary: true))
            if let message {
                Text(message).font(.subheadline).foregroundStyle(ForgeInk.amber).accessibilityIdentifier("referenceStatus")
            }
            if !guides.isEmpty {
                Button("Clear loaded notes", systemImage: "trash") {
                    request?.cancel(); fetching = false
                    guides = []; message = nil
                }.buttonStyle(ForgeActionStyle())
            }
            ForEach(guides) { guide in
                ForgeSheetRow(title: guide.title, detail: guide.text, icon: "book")
                    .padding(10).modifier(ForgeTile())
            }
        }
        .onDisappear { request?.cancel() }
    }

    private func fetch() {
        fetching = true
        message = nil
        guides = []
        request = Task {
            do {
                let documents = try await ForgeBenchService.load()
                try Task.checkCancellation()
                guides = documents
                message = "\(documents.count) bench notes loaded."
            } catch {
                if !Task.isCancelled { message = error.localizedDescription }
            }
            if !Task.isCancelled { fetching = false }
        }
    }
}
