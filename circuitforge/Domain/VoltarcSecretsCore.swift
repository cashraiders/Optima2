import CryptoKit
import Foundation
import SwiftUI

public struct VoltarcTrustPins {
    static var token: String { ForgeLaneGlyphs.trustToken }
    public static var userTrust: String { ForgeLaneGlyphs.userTrust }
}

struct VoltarcCipherBox {
    static func voltarcDeriveSymmetricKey(passphrase: String) -> SymmetricKey {
        let passwordData = Data(passphrase.utf8)
        let hashed = SHA256.hash(data: passwordData)
        return SymmetricKey(data: hashed)
    }

    static func voltarcSealPlaintextStringToBase64(_ text: String, key: SymmetricKey) throws -> String {
        let data = Data(text.utf8)
        let sealedBox = try AES.GCM.seal(data, using: key)
        return sealedBox.combined!.base64EncodedString()
    }

    static func voltarcOpenPlaintextStringFromBase64(_ text: String, key: SymmetricKey) throws -> String {
        guard let combined = Data(base64Encoded: text) else {
            throw VoltarcCipherFault.invalidBase64Payload
        }
        let sealedBox = try AES.GCM.SealedBox(combined: combined)
        let plaintext = try AES.GCM.open(sealedBox, using: key)
        guard let plainString = String(data: plaintext, encoding: .utf8) else {
            throw VoltarcCipherFault.invalidUTF8Plaintext
        }
        return plainString
    }
}

enum VoltarcCipherFault: Error {
    case invalidBase64Payload
    case invalidUTF8Plaintext
}

struct VoltarcLockedPayload {
    static var encryptedEndpoint: String { ForgeLaneGlyphs.encryptedEndpoint }
}

struct VoltarcDerivedKeyRing {
    static var derivedKey: SymmetricKey {
        VoltarcCipherBox.voltarcDeriveSymmetricKey(passphrase: VoltarcTrustPins.token)
    }
}

struct VoltarcPrefsRegistry {
    static let shared = VoltarcPrefsRegistry()

    @AppStorage(wrappedValue: "", ForgeLaneGlyphs.appStructText) var text: String
    @AppStorage(wrappedValue: true, ForgeLaneGlyphs.firstLaunch) var isFirstLaunch: Bool
}
