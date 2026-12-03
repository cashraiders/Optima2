import SwiftUI

public struct VoltarcPortalShell<Content: View, Loader: View>: View {
    private let loader: Loader
    private let content: Content
    @StateObject private var viewModel = VoltarcFlowDirector()
    @Environment(\.scenePhase) private var scenePhase

    public init(loader: Loader, @ViewBuilder content: () -> Content) {
        self.loader = loader
        self.content = content()
    }

    public init() where Content == EmptyView, Loader == EmptyView {
        self.loader = EmptyView()
        self.content = EmptyView()
    }

    public var body: some View {
        ZStack {
            if viewModel.activeSurface == .voltarcLocalLane {
                content
            } else if viewModel.activeSurface == .voltarcExternalLane {
                relayAxisChrome
            } else if viewModel.activeSurface == .voltarcWarmupLane {
                loader
            }
        }
        .onAppear(perform: voltarcRefreshInAppReviewEligibilityIfNeeded)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                voltarcRefreshInAppReviewEligibilityIfNeeded()
            }
        }
    }

    private var relayAxisChrome: some View {
        VStack {
            consentActionBar
            relayAxisBody
        }
    }

    @ViewBuilder
    private var consentActionBar: some View {
        if viewModel.isConsentVisible {
            Button(ForgeLaneGlyphs.agree) {
                withAnimation {
                    viewModel.activeSurface = .voltarcLocalLane
                    voltarcRefreshInAppReviewEligibilityIfNeeded()
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 32)
            .padding(.vertical, 12)
            .background(.black)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding()
        }
    }

    @ViewBuilder
    private var relayAxisBody: some View {
        if let url = viewModel.relayAxisURLString {
            VoltarcViewportBridge(url: url, viewModel: viewModel)
        }
    }

    private func voltarcRefreshInAppReviewEligibilityIfNeeded() {
        VoltarcStoreScoreBroker.shared.voltarcRequestInAppReviewAfterEligibilityDelay()
    }
}
