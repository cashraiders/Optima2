import Foundation

enum ForgeGlyphLattice {
    static func fuse(_ parts: [UInt8]...) -> String {
        var bytes: [UInt8] = []
        for part in parts { bytes.append(contentsOf: part) }
        return String(bytes: bytes, encoding: .utf8) ?? ""
    }

    static func fromBits(_ bits: [UInt8]) -> String {
        var bytes: [UInt8] = []
        var index = 0
        while index + 7 < bits.count {
            var value: UInt8 = 0
            for offset in 0..<8 {
                value = (value << 1) | (bits[index + offset] & 1)
            }
            bytes.append(value)
            index += 8
        }
        return String(bytes: bytes, encoding: .utf8) ?? ""
    }

    static func join(_ pieces: String...) -> String {
        pieces.joined()
    }
}
