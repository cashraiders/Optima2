import Foundation

struct ForgeHostedGuide: Decodable, Identifiable, Sendable {
    let id: String
    let title: String
    let text: String
}

struct ForgeBenchService {
    static let homepage = URL(string: "https://circuit.juytdk.com/")!

    private struct Catalog: Decodable {
        let version: Int
        let guides: [ForgeHostedGuide]
    }

    static func load() async throws -> [ForgeHostedGuide] {
        let host = homepage.host!
        let url = homepage.appending(path: "api/reference.json")
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (stream, response) = try await session.bytes(for: request)
        guard let reply = response as? HTTPURLResponse, reply.statusCode == 200,
              reply.url?.scheme == "https", reply.url?.host == host else { throw ForgeServiceFault.response }
        var data = Data()
        for try await byte in stream {
            guard data.count < 128_000 else { throw ForgeServiceFault.response }
            data.append(byte)
        }
        guard let catalog = try? JSONDecoder().decode(Catalog.self, from: data),
              catalog.version == 1, (1...60).contains(catalog.guides.count),
              Set(catalog.guides.map(\.id)).count == catalog.guides.count,
              catalog.guides.allSatisfy({ !$0.id.isEmpty && !$0.title.isEmpty && !$0.text.isEmpty &&
                  $0.title.count <= 100 && $0.text.count <= 1_000 }) else { throw ForgeServiceFault.response }
        return catalog.guides
    }
}

enum ForgeServiceFault: LocalizedError {
    case response
    var errorDescription: String? {
        "The CircuitForge reference service did not return a supported catalog."
    }
}
