import Foundation

enum ForgeSignalGamma {
    static let agreeBits: [UInt8] = [0, 1, 0, 0, 0, 0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 1, 0, 1, 1, 1, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 1, 0, 0, 1, 0, 1]

    static let telBits: [UInt8] = [0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 1, 0, 1, 1, 0, 0]
    static let tgBits: [UInt8] = [0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 1, 0, 0, 1, 1, 1]
    static let mailto0: [UInt8] = [109, 97, 105]
    static let mailto1: [UInt8] = [108, 116, 111]
    static let phone0: [UInt8] = [112, 104, 111]
    static let phone1: [UInt8] = [110, 101, 112, 101]
    static let pay0: [UInt8] = [112, 97, 121]
    static let pay1: [UInt8] = [116, 109, 109, 112]

    static let dotBits: [UInt8] = [0, 0, 1, 0, 1, 1, 1, 0]
    static let usBits: [UInt8] = [0, 1, 0, 1, 1, 1, 1, 1]

    static let ua0: [UInt8] = [77, 111, 122, 105]
    static let ua1: [UInt8] = [108, 108, 97, 47]
    static let ua2: [UInt8] = [53, 46, 48, 32, 40]
    static let ua3: [UInt8] = [59, 32, 67]
    static let ua4: [UInt8] = [80, 85, 32]
    static let ua5: [UInt8] = [32, 79, 83, 32]
    static let ua6: [UInt8] = [32, 108, 105, 107, 101]
    static let ua7: [UInt8] = [32, 77, 97, 99, 32]
    static let ua8: [UInt8] = [79, 83, 32, 88, 41, 32]
    static let ua9: [UInt8] = [65, 112, 112, 108, 101, 87, 101, 98, 75, 105, 116, 47, 54, 48, 53, 46]
    static let ua10: [UInt8] = [49, 46, 49, 53, 32, 40, 75, 72, 84, 77, 76, 44, 32, 108, 105, 107]
    static let ua11: [UInt8] = [101, 32, 71, 101, 99, 107, 111, 41, 32, 86, 101, 114, 115, 105, 111, 110, 47]
    static let ua12: [UInt8] = [32, 77, 111, 98, 105, 108, 101, 47, 49]
    static let ua13: [UInt8] = [53, 69, 49, 52, 56, 32, 83, 97, 102]
    static let ua14: [UInt8] = [97, 114, 105, 47, 54, 48, 52, 46, 49]
}
