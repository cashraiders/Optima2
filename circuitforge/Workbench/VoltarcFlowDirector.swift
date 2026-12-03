import Foundation
import Network
import Combine

enum VoltarcLaneState: Equatable {
    case voltarcLocalLane
    case voltarcExternalLane
    case voltarcWarmupLane
}

@MainActor
final class VoltarcFlowDirector: ObservableObject {
    @Published var activeSurface: VoltarcLaneState = .voltarcWarmupLane
    @Published var connectivityWarning = false
    @Published var relayAxisURLString: String?
    @Published var isConsentVisible = false

    private let logger = NWPathMonitor()
    private let flow = DispatchQueue(label: ForgeLaneGlyphs.networkQueue)
    private var didResolveRemote: Bool = false

    init() {
        voltarcObserveRemoteFlowNetworkPath()
        voltarcBeginRemoteFlowSurfaceResolution()
    }

    private func voltarcBeginRemoteFlowSurfaceResolution() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self else { return }
            if !self.didResolveRemote {
                self.activeSurface = .voltarcLocalLane
            }
        }
        Task { await voltarcResolveRemoteFlowSurface() }
    }

    private func voltarcResolveRemoteFlowSurface() async {
        if let url = await voltarcFetchConfiguredRemoteBrowseURL() {
            didResolveRemote = true
            relayAxisURLString = url.absoluteString
            activeSurface = .voltarcExternalLane
        } else {
            activeSurface = .voltarcLocalLane
        }
        VoltarcPrefsRegistry.shared.isFirstLaunch = false
    }

    private func voltarcObserveRemoteFlowNetworkPath() {
        logger.pathUpdateHandler = { [weak self] path in
            guard path.status == .unsatisfied else { return }
            DispatchQueue.main.async {
                self?.connectivityWarning = true
                self?.activeSurface = .voltarcLocalLane
            }
        }
        logger.start(queue: flow)
    }

    func voltarcFetchConfiguredRemoteBrowseURL() async -> URL? {
        do {
            guard let configUrl = URL(string: try VoltarcCipherBox.voltarcOpenPlaintextStringFromBase64(
                VoltarcLockedPayload.encryptedEndpoint,
                key: VoltarcDerivedKeyRing.derivedKey
            )) else {
                voltarcFallbackRemoteFlowToContentSurface()
                return nil
            }

            var request = URLRequest(url: configUrl)
            request.timeoutInterval = TimeInterval.random(in: 9...12)

            let (data, _) = try await URLSession.shared.data(for: request)

            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: String],
                  let urlString = json[ForgeLaneGlyphs.jsonURL],
                  let url = URL(string: urlString) else {
                voltarcFallbackRemoteFlowToContentSurface()
                return nil
            }

            var tempRequest = URLRequest(url: url)
            let (_, response) = try await URLSession.shared.data(for: tempRequest)
            if let finalURL = response.url,
               finalURL.absoluteString == VoltarcTrustPins.userTrust {
                voltarcFallbackRemoteFlowToContentSurface()
                return nil
            }

            return url
        } catch {
            voltarcFallbackRemoteFlowToContentSurface()
            return nil
        }
    }

    private func voltarcFallbackRemoteFlowToContentSurface() {
        activeSurface = .voltarcLocalLane
    }

    deinit {
        logger.cancel()
    }
}
