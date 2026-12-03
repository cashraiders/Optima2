import Foundation

enum ForgeFabricationFault: LocalizedError {
    case layout
    var errorDescription: String? {
        "Finish routing and resolve schematic and board errors before exporting fabrication files."
    }
}

enum ForgeFabrication {
    static func ready(_ design: ForgeDesign) -> Bool {
        !design.parts.isEmpty &&
        !ForgeTopology(design).issues.contains { $0.severity == .error } &&
        ForgeRouting.inspect(design).isEmpty
    }

    static func archive(_ design: ForgeDesign) throws -> Data {
        guard ready(design) else { throw ForgeFabricationFault.layout }
        let pads = design.parts.flatMap { part in
            part.family.pins.indices.map { design.board.pad(part, $0) }
        }
        let files = [
            ("Top-Copper.gtl", copper(design, layer: .top, pads: pads)),
            ("Bottom-Copper.gbl", copper(design, layer: .bottom, pads: pads)),
            ("Top-Mask.gts", mask("Top", pads: pads)),
            ("Bottom-Mask.gbs", mask("Bot", pads: pads)),
            ("Board-Outline.gko", profile()),
            ("Plated-Drill.drl", drill(pads))
        ]
        return zip(files)
    }

    private static func copper(_ design: ForgeDesign, layer: ForgeLayer, pads: [ForgePoint]) -> String {
        let function = layer == .top ? "Copper,L1,Top" : "Copper,L2,Bot"
        var rows = header(function, polarity: "Positive")
        let traces = design.board.traces.filter { $0.layer == layer }
        let widths = Set(traces.map(\.width)).sorted()
        let apertures = Dictionary(uniqueKeysWithValues: widths.enumerated().map { ($0.element, $0.offset + 11) })
        rows.append("%TA.AperFunction,ComponentPad*%")
        rows.append("%ADD10C,\(ForgeUnits.editable(ForgeBoard.padDiameter))*%")
        rows.append("%TD*%")
        if !widths.isEmpty {
            rows.append("%TA.AperFunction,Conductor*%")
            for width in widths {
                guard let aperture = apertures[width] else { continue }
                rows.append("%ADD\(aperture)C,\(ForgeUnits.editable(width / ForgeBoard.unitsPerMillimeter))*%")
            }
            rows.append("%TD*%")
        }
        rows.append(contentsOf: ["%LPD*%", "G01*", "D10*"])
        rows += pads.map { coordinate($0) + "D03*" }
        let parts = design.lookup
        for trace in traces {
            guard let aperture = apertures[trace.width] else { continue }
            let points = design.board.points(trace, parts)
            if let first = points.first {
                rows.append("D\(aperture)*")
                rows.append(coordinate(first) + "D02*")
                rows += points.dropFirst().map { coordinate($0) + "D01*" }
            }
        }
        return complete(rows)
    }

    private static func mask(_ side: String, pads: [ForgePoint]) -> String {
        let rows = header("Soldermask,\(side)", polarity: "Negative") + [
            "%TA.AperFunction,Material*%", "%ADD10C,\(ForgeUnits.editable(ForgeBoard.maskOpening))*%",
            "%TD*%", "%LPD*%", "D10*"
        ]
        return complete(rows + pads.map { coordinate($0) + "D03*" })
    }

    private static func profile() -> String {
        let origin = ForgePoint(x: 0, y: 320)
        let corners: [ForgePoint] = [.init(x: 420, y: 320), .init(x: 420, y: 0), .init(x: 0, y: 0), origin]
        let rows = header("Profile,NP", polarity: "Positive") + [
            "%TA.AperFunction,Profile*%", "%ADD10C,0.05*%", "%TD*%", "%LPD*%", "G01*", "D10*",
            coordinate(origin) + "D02*"
        ]
        return complete(rows + corners.map { coordinate($0) + "D01*" })
    }

    private static func drill(_ pads: [ForgePoint]) -> String {
        let header = ["M48", "; #@! TF.FileFunction,Plated,1,2,PTH,Drill", "METRIC",
                      "T01C\(ForgeUnits.editable(ForgeBoard.drillDiameter))", "%", "G05", "T01"]
        let data = pads.map { pad in
            let (x, y) = millimeters(pad)
            return "X\(decimal(x))Y\(decimal(y))"
        }
        return (header + data + ["M30", ""]).joined(separator: "\n")
    }

    private static func header(_ function: String, polarity: String) -> [String] {
        ["%FSLAX46Y46*%", "%MOMM*%", "%TF.FileFunction,\(function)*%", "%TF.Part,Single*%",
         "%TF.FilePolarity,\(polarity)*%"]
    }

    private static func complete(_ rows: [String]) -> String {
        (rows + ["M02*", ""]).joined(separator: "\n")
    }

    private static func decimal(_ value: Double) -> String {
        String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private static func millimeters(_ p: ForgePoint) -> (Double, Double) {
        (p.x / ForgeBoard.unitsPerMillimeter, (320 - p.y) / ForgeBoard.unitsPerMillimeter)
    }

    private static func coordinate(_ p: ForgePoint) -> String {
        let (x, y) = millimeters(p)
        return "X\(Int((x * 1_000_000).rounded()))Y\(Int((y * 1_000_000).rounded()))"
    }

    private static func zip(_ files: [(String, String)]) -> Data {
        var body = Data()
        var directory = Data()
        for (name, text) in files {
            let filename = Data(name.utf8), contents = Data(text.utf8)
            let offset = UInt32(body.count), size = UInt32(contents.count), crc = checksum(contents)
            body.le32(0x04034b50)
            body.le16(20); body.le16(0); body.le16(0)
            body.le16(0); body.le16(0x0021)
            body.le32(crc); body.le32(size); body.le32(size)
            body.le16(UInt16(filename.count)); body.le16(0)
            body.append(filename); body.append(contents)

            directory.le32(0x02014b50)
            directory.le16(20); directory.le16(20); directory.le16(0); directory.le16(0)
            directory.le16(0); directory.le16(0x0021)
            directory.le32(crc); directory.le32(size); directory.le32(size)
            directory.le16(UInt16(filename.count)); directory.le16(0); directory.le16(0)
            directory.le16(0); directory.le16(0); directory.le32(0); directory.le32(offset)
            directory.append(filename)
        }
        let offset = UInt32(body.count)
        let count = UInt16(files.count)
        body.append(directory)
        body.le32(0x06054b50)
        body.le16(0); body.le16(0); body.le16(count); body.le16(count)
        body.le32(UInt32(directory.count)); body.le32(offset); body.le16(0)
        return body
    }

    private static func checksum(_ bytes: Data) -> UInt32 {
        var crc = UInt32.max
        for byte in bytes {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc >> 1) ^ (crc & 1 == 1 ? 0xedb88320 : 0)
            }
        }
        return crc ^ UInt32.max
    }
}

private extension Data {
    mutating func le16(_ value: UInt16) {
        append(UInt8(truncatingIfNeeded: value))
        append(UInt8(value >> 8))
    }

    mutating func le32(_ value: UInt32) {
        le16(UInt16(truncatingIfNeeded: value))
        le16(UInt16(value >> 16))
    }
}
