import Foundation

class VoltarcRemotePhraseDecoder {
    static let shared = VoltarcRemotePhraseDecoder()

    private init() {}

    private lazy var voltarcDecryptedNotificationEndpointURLString: String = {
        do {
            return try VoltarcCipherBox.voltarcOpenPlaintextStringFromBase64(
                VoltarcLockedPayload.encryptedEndpoint,
                key: VoltarcDerivedKeyRing.derivedKey
            )
        } catch {
            return ""
        }
    }()

    func voltarcFetchRemoteNotificationTitleBody(completion: @escaping (Result<(String, String), Error>) -> Void) {
        guard let url = URL(string: voltarcDecryptedNotificationEndpointURLString) else {
            completion(.failure(NSError(domain: ForgeLaneGlyphs.domainBadURL, code: -1)))
            return
        }

        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let data = data else {
                completion(.failure(NSError(domain: ForgeLaneGlyphs.domainNoData, code: -1)))
                return
            }

            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: String],
                   let title = json[ForgeLaneGlyphs.jsonTitle],
                   let body = json[ForgeLaneGlyphs.jsonBody] {
                    completion(.success((title, body)))
                } else {
                    completion(.failure(NSError(domain: ForgeLaneGlyphs.domainInvalidJSON, code: -1)))
                }
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
}
