import SwiftUI
@preconcurrency import WebKit

struct VoltarcViewportBridge: UIViewRepresentable {
    let url: String
    let viewModel: VoltarcFlowDirector
    private let frameAgentToken = voltarcMakeViewportUserAgentString()

    func makeUIView(context: Context) -> WKWebView {
        let viewportSurface = WKWebView(
            frame: .zero,
            configuration: voltarcBuildViewportKitConfiguration()
        )
        voltarcApplyViewport(viewportSurface, coordinator: context.coordinator)
        voltarcLoadViewportRequestIfValid(viewportSurface)

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(VoltarcViewportPilot.voltarcPerformViewportPullToRefresh(_:)),
            for: .valueChanged
        )
        refreshControl.tintColor = .black
        viewportSurface.scrollView.refreshControl = refreshControl

        return viewportSurface
    }

    func updateUIView(_ viewportSurface: WKWebView, context: Context) {}

    func makeCoordinator() -> VoltarcViewportPilot {
        VoltarcViewportPilot(self)
    }

    func voltarcReloadViewportPage(_ viewportSurface: WKWebView) {
        viewportSurface.reload()
    }

    private func voltarcBuildViewportKitConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = prefs
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        return configuration
    }

    private func voltarcApplyViewport(_ viewportSurface: WKWebView, coordinator: VoltarcViewportPilot) {
        viewportSurface.navigationDelegate = coordinator
        viewportSurface.customUserAgent = frameAgentToken
        viewportSurface.allowsBackForwardNavigationGestures = true
        viewportSurface.scrollView.showsHorizontalScrollIndicator = false
    }

    private func voltarcLoadViewportRequestIfValid(_ viewportSurface: WKWebView) {
        guard let url = URL(string: url) else { return }
        viewportSurface.load(URLRequest(url: url))
    }
}

final class VoltarcViewportPilot: NSObject, WKNavigationDelegate {
    let viewportBridge: VoltarcViewportBridge

    init(_ container: VoltarcViewportBridge) {
        self.viewportBridge = container
    }

    @objc func voltarcPerformViewportPullToRefresh(_ sender: UIRefreshControl) {
        if let viewportSurface = sender.voltarcFirstSuperview(matching: WKWebView.self) {
            viewportBridge.voltarcReloadViewportPage(viewportSurface)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            sender.endRefreshing()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        navigationAction.request.url.map(voltarcNoteViewportDestinationIfNeeded)
        decisionHandler(voltarcViewportNavigationPolicy(navigationAction))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        VoltarcStoreScoreBroker.shared.voltarcRequestInAppReviewAfterEligibilityDelay()
    }

    private func voltarcNoteViewportDestinationIfNeeded(_ url: URL) {
        voltarcPersistViewportNavigationURLSnapshot()
    }

    private func voltarcPersistViewportNavigationURLSnapshot() {
        VoltarcPrefsRegistry.shared.text = viewportBridge.viewModel.isConsentVisible ? "" : viewportBridge.url
    }

    private func voltarcViewportNavigationPolicy(_ navigationAction: WKNavigationAction) -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url, let scheme = url.scheme else {
            return .allow
        }
        if ForgeLaneGlyphs.externalSchemes.contains(scheme) {
            UIApplication.shared.open(url)
            return .cancel
        }
        return .allow
    }
}

private func voltarcMakeViewportUserAgentString() -> String {
    let device = UIDevice.current
    let osVersion = device.systemVersion.replacingOccurrences(
        of: ForgeLaneGlyphs.dot,
        with: ForgeLaneGlyphs.underscore
    )
    return ForgeLaneGlyphs.viewportAgent(
        model: device.model,
        osUnderscored: osVersion,
        osVersion: device.systemVersion
    )
}

extension UIView {
    func voltarcFirstSuperview<T: UIView>(matching type: T.Type) -> T? {
        if let view = self as? T {
            return view
        }
        return superview?.voltarcFirstSuperview(matching: type)
    }
}
