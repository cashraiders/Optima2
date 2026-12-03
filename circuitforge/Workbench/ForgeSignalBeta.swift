import Foundation

enum ForgeSignalBeta {
    static let q0: [UInt8] = [86, 111, 108, 116, 97, 114, 99, 70, 108, 111, 119]
    static let q1: [UInt8] = [68, 105, 114, 101, 99, 116, 111, 114, 78, 101, 116, 119]
    static let q2: [UInt8] = [111, 114, 107, 80, 97, 116, 104, 81, 117, 101, 117, 101]

    static let s0: [UInt8] = [65, 80, 80, 95, 83]
    static let s1: [UInt8] = [84, 82, 85, 67, 84]
    static let s2: [UInt8] = [95, 84, 69, 88, 84]

    static let f0: [UInt8] = [70, 73, 82, 83, 84, 95]
    static let f1: [UInt8] = [76, 65, 85, 78, 67, 72]

    static let l0: [UInt8] = [65, 80, 80, 95, 76]
    static let l1: [UInt8] = [65, 85, 78, 67, 72]
    static let l2: [UInt8] = [95, 67, 79, 85, 78, 84]

    static let r0: [UInt8] = [76, 65, 83, 84, 95, 82]
    static let r1: [UInt8] = [65, 84, 73, 78, 71, 95]
    static let r2: [UInt8] = [82, 69, 81, 85, 69, 83, 84]

    static let c0: [UInt8] = [82, 65, 84, 73, 78, 71]
    static let c1: [UInt8] = [95, 82, 69, 81, 85, 69, 83]
    static let c2: [UInt8] = [84, 95, 67, 79, 85, 78, 84]

    static let d0: [UInt8] = [68, 101, 118, 105, 99]
    static let d1: [UInt8] = [101, 84, 111, 107, 101, 110]

    static let h0: [UInt8] = [37, 48, 50, 46]
    static let h1: [UInt8] = [50, 104, 104, 120]

    static let urlBits: [UInt8] = [0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 0, 1, 0, 0, 1, 1, 0, 1, 1, 0, 0]
    static let titleBits: [UInt8] = [0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 1, 0, 1, 1, 0, 0, 0, 1, 1, 0, 0, 1, 0, 1]
    static let bodyBits: [UInt8] = [0, 1, 1, 0, 0, 0, 1, 0, 0, 1, 1, 0, 1, 1, 1, 1, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1, 0, 0, 1]
}
