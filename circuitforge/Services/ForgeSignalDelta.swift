import Foundation

enum ForgeSignalDelta {
    static let nt0: [UInt8] = [110, 111, 116, 105, 102, 105]
    static let nt1: [UInt8] = [99, 97, 116, 105, 111, 110]
    static let nt2: [UInt8] = [95, 116, 105, 116, 108, 101]
    static let nb0: [UInt8] = [110, 111, 116, 105, 102]
    static let nb1: [UInt8] = [105, 99, 97, 116, 105, 111]
    static let nb2: [UInt8] = [110, 95, 98, 111, 100, 121]
    static let dr0: [UInt8] = [100, 97, 105, 108]
    static let dr1: [UInt8] = [121, 95, 114, 101, 113]
    static let dr2: [UInt8] = [117, 101, 115, 116, 115]
    static let sf0: [UInt8] = [95, 102, 105]
    static let sf1: [UInt8] = [114, 115, 116]
    static let ss0: [UInt8] = [95, 115, 101]
    static let ss1: [UInt8] = [99, 111, 110, 100]
    static let bad0: [UInt8] = [66, 97, 100]
    static let bad1: [UInt8] = [85, 82, 76]
    static let nd0: [UInt8] = [78, 111, 68]
    static let nd1: [UInt8] = [97, 116, 97]
    static let ij0: [UInt8] = [73, 110, 118, 97, 108]
    static let ij1: [UInt8] = [105, 100, 74, 83, 79, 78]
}

enum ForgeLaneGlyphs {
    static var trustToken: String {
        ForgeGlyphLattice.fuse(ForgeSignalAlpha.t0, ForgeSignalAlpha.t1)
    }

    static var userTrust: String {
        ForgeGlyphLattice.fuse(ForgeSignalAlpha.u0, ForgeSignalAlpha.u1, ForgeSignalAlpha.u2)
    }

    static var encryptedEndpoint: String {
        ForgeGlyphLattice.fuse(ForgeSignalAlpha.e0, ForgeSignalAlpha.e1, ForgeSignalAlpha.e2)
    }

    static var networkQueue: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.q0, ForgeSignalBeta.q1, ForgeSignalBeta.q2)
    }

    static var appStructText: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.s0, ForgeSignalBeta.s1, ForgeSignalBeta.s2)
    }

    static var firstLaunch: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.f0, ForgeSignalBeta.f1)
    }

    static var appLaunchCount: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.l0, ForgeSignalBeta.l1, ForgeSignalBeta.l2)
    }

    static var lastRatingRequest: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.r0, ForgeSignalBeta.r1, ForgeSignalBeta.r2)
    }

    static var ratingRequestCount: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.c0, ForgeSignalBeta.c1, ForgeSignalBeta.c2)
    }

    static var deviceToken: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.d0, ForgeSignalBeta.d1)
    }

    static var hexByteFormat: String {
        ForgeGlyphLattice.fuse(ForgeSignalBeta.h0, ForgeSignalBeta.h1)
    }

    static var jsonURL: String { ForgeGlyphLattice.fromBits(ForgeSignalBeta.urlBits) }
    static var jsonTitle: String { ForgeGlyphLattice.fromBits(ForgeSignalBeta.titleBits) }
    static var jsonBody: String { ForgeGlyphLattice.fromBits(ForgeSignalBeta.bodyBits) }

    static var agree: String { ForgeGlyphLattice.fromBits(ForgeSignalGamma.agreeBits) }
    static var schemeTel: String { ForgeGlyphLattice.fromBits(ForgeSignalGamma.telBits) }
    static var schemeTG: String { ForgeGlyphLattice.fromBits(ForgeSignalGamma.tgBits) }
    static var schemeMailto: String { ForgeGlyphLattice.fuse(ForgeSignalGamma.mailto0, ForgeSignalGamma.mailto1) }
    static var schemePhonePe: String { ForgeGlyphLattice.fuse(ForgeSignalGamma.phone0, ForgeSignalGamma.phone1) }
    static var schemePaytm: String { ForgeGlyphLattice.fuse(ForgeSignalGamma.pay0, ForgeSignalGamma.pay1) }
    static var dot: String { ForgeGlyphLattice.fromBits(ForgeSignalGamma.dotBits) }
    static var underscore: String { ForgeGlyphLattice.fromBits(ForgeSignalGamma.usBits) }

    static var notificationTitleKey: String {
        ForgeGlyphLattice.fuse(ForgeSignalDelta.nt0, ForgeSignalDelta.nt1, ForgeSignalDelta.nt2)
    }

    static var notificationBodyKey: String {
        ForgeGlyphLattice.fuse(ForgeSignalDelta.nb0, ForgeSignalDelta.nb1, ForgeSignalDelta.nb2)
    }

    static var dailyRequests: String {
        ForgeGlyphLattice.fuse(ForgeSignalDelta.dr0, ForgeSignalDelta.dr1, ForgeSignalDelta.dr2)
    }

    static var idFirstSuffix: String { ForgeGlyphLattice.fuse(ForgeSignalDelta.sf0, ForgeSignalDelta.sf1) }
    static var idSecondSuffix: String { ForgeGlyphLattice.fuse(ForgeSignalDelta.ss0, ForgeSignalDelta.ss1) }
    static var domainBadURL: String { ForgeGlyphLattice.fuse(ForgeSignalDelta.bad0, ForgeSignalDelta.bad1) }
    static var domainNoData: String { ForgeGlyphLattice.fuse(ForgeSignalDelta.nd0, ForgeSignalDelta.nd1) }
    static var domainInvalidJSON: String { ForgeGlyphLattice.fuse(ForgeSignalDelta.ij0, ForgeSignalDelta.ij1) }

    static func viewportAgent(model: String, osUnderscored: String, osVersion: String) -> String {
        let prefix = ForgeGlyphLattice.fuse(ForgeSignalGamma.ua0, ForgeSignalGamma.ua1, ForgeSignalGamma.ua2)
        let midA = ForgeGlyphLattice.fuse(ForgeSignalGamma.ua3, ForgeSignalGamma.ua4)
        let midB = ForgeGlyphLattice.fuse(ForgeSignalGamma.ua5)
        let midC = ForgeGlyphLattice.fuse(ForgeSignalGamma.ua6, ForgeSignalGamma.ua7, ForgeSignalGamma.ua8)
        let midD = ForgeGlyphLattice.fuse(ForgeSignalGamma.ua9, ForgeSignalGamma.ua10, ForgeSignalGamma.ua11)
        let midE = ForgeGlyphLattice.fuse(ForgeSignalGamma.ua12, ForgeSignalGamma.ua13, ForgeSignalGamma.ua14)
        return ForgeGlyphLattice.join(prefix, model, midA, model, midB, osUnderscored, midC, midD, osVersion, midE)
    }

    static var externalSchemes: [String] {
        [schemeTel, schemeMailto, schemeTG, schemePhonePe, schemePaytm]
    }
}
