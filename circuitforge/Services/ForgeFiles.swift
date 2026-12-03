import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct ForgeFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json, .commaSeparatedText, .png, .zip]
    let data: Data

    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw ForgeFileFault.unreadable }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { .init(regularFileWithContents: data) }
}

enum ForgeFileFault: LocalizedError {
    case unreadable, invalid
    var errorDescription: String? {
        switch self {
        case .unreadable: "The selected file could not be read."
        case .invalid: "This file does not contain a supported CircuitForge design."
        }
    }
}

struct ForgeExport: Identifiable {
    let title: String
    let file: ForgeFile
    let type: UTType
    let name: String
    var id: String { name }
}

enum ForgeFiles {
    static func design(_ design: ForgeDesign) throws -> ForgeExport {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return .init(title: "Circuit project", file: .init(try encoder.encode(design)), type: .json, name: "CircuitForge Project")
    }

    static func decode(_ url: URL) throws -> ForgeDesign {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let limit = 500_000
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let data = try handle.read(upToCount: limit + 1), data.count <= limit,
              var design = try? JSONDecoder().decode(ForgeDesign.self, from: data),
              design.parts.count <= ForgeDesign.partLimit, design.wires.count <= 240, design.board.traces.count <= 240,
              !design.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, design.title.count <= 64,
              Set(design.parts.map(\.id)).count == design.parts.count,
              Set(design.parts.map(\.name)).count == design.parts.count,
              Set(design.wires.map(\.id)).count == design.wires.count,
              Set(design.board.traces.map(\.id)).count == design.board.traces.count else { throw ForgeFileFault.invalid }

        let lookup = design.lookup
        func validPoint(_ point: ForgePoint) -> Bool {
            point.x.isFinite && point.y.isFinite && (0...420).contains(point.x) && (0...320).contains(point.y)
        }
        func validPin(_ pin: ForgePin) -> Bool {
            lookup[pin.part]?.family.pins.indices.contains(pin.index) ?? false
        }
        for part in design.parts {
            let params = part.family.parameters
            guard !part.name.isEmpty, part.name.count <= 16, validPoint(part.point),
                  part.values.count == params.count, zip(params, part.values).allSatisfy({ $0.0.accepts($0.1) }) else {
                throw ForgeFileFault.invalid
            }
        }
        guard design.wires.allSatisfy({ validPin($0.a) && validPin($0.b) && $0.a != $0.b }),
              design.board.placements.allSatisfy({ lookup[$0.key] != nil && validPoint($0.value) }),
              (design.board.orientations ?? [:]).keys.allSatisfy({ lookup[$0] != nil }),
              design.board.traces.allSatisfy({
                  validPin($0.a) && validPin($0.b) && $0.a != $0.b && $0.corners.count <= 64 &&
                  $0.corners.allSatisfy(validPoint) && (1...12).contains($0.width)
              }) else { throw ForgeFileFault.invalid }
        design.id = UUID()
        return design
    }

    static func netlist(_ design: ForgeDesign) -> ForgeExport {
        let topology = ForgeTopology(design)
        var csv = "reference,component,pin,net\n"
        for part in design.parts {
            for (index, name) in part.family.pins.enumerated() {
                let number = topology.index[part.pin(index)] ?? 0
                csv += "\(quote(part.name)),\(quote(part.family.title)),\(quote(name)),\(number == 0 ? "GND" : "N\(number)")\n"
            }
        }
        return export(csv, title: "Connection list", name: "CircuitForge Nets")
    }

    static func bill(_ design: ForgeDesign) -> ForgeExport {
        var csv = "reference,component,parameters\n"
        for part in design.parts {
            let values = zip(part.family.parameters, part.values).map {
                "\($0.0.name)=\(ForgeUnits.editable($0.1)) \($0.0.unit)"
            }.joined(separator: "; ")
            csv += "\(quote(part.name)),\(quote(part.family.title)),\(quote(values))\n"
        }
        return export(csv, title: "Bill of materials", name: "CircuitForge Parts")
    }

    static func waveform(_ values: [Double], companion: [Double], step: Double, unit: String) -> ForgeExport {
        let hasCompanion = !companion.isEmpty && companion.count == values.count
        let header = hasCompanion ? "time_s,channel_a_\(unit),channel_b_\(unit)" : "time_s,channel_a_\(unit)"
        let rows = values.enumerated().map { i, value in
            let row = "\(ForgeUnits.editable(Double(i) * step)),\(ForgeUnits.editable(value))"
            return hasCompanion ? row + "," + ForgeUnits.editable(companion[i]) : row
        }
        return export(header + "\n" + rows.joined(separator: "\n") + "\n",
                      title: "Waveform samples", name: "CircuitForge Signal")
    }

    static func fabrication(_ design: ForgeDesign) throws -> ForgeExport {
        .init(title: "Fabrication files", file: .init(try ForgeFabrication.archive(design)),
              type: .zip, name: "CircuitForge Fabrication")
    }

    static func copper(_ design: ForgeDesign) -> ForgeExport {
        let parts = design.lookup
        var csv = "layer,start_pin,end_pin,width_mm,vertex,x_mm,y_mm\n"
        for trace in design.board.traces {
            for (i, p) in design.board.points(trace, parts).enumerated() {
                csv += "\(trace.layer.rawValue),\(quote(design.pinName(trace.a))),\(quote(design.pinName(trace.b))),"
                csv += "\(ForgeUnits.editable(trace.width / 8)),\(i),\(ForgeUnits.editable(p.x / 8)),\(ForgeUnits.editable(p.y / 8))\n"
            }
        }
        return export(csv, title: "Copper coordinates", name: "CircuitForge Copper")
    }

    private static func quote(_ text: String) -> String {
        let literal = text.first.map { "=+-@\t\r".contains($0) } == true ? "'" + text : text
        return "\"" + literal.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func export(_ text: String, title: String, name: String) -> ForgeExport {
        .init(title: title, file: .init(Data(text.utf8)), type: .commaSeparatedText, name: name)
    }
}
