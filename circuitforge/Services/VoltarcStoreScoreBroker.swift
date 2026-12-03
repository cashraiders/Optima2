import Combine
import Foundation
import StoreKit
import SwiftUI

final class VoltarcStoreScoreBroker: ObservableObject {
    static let shared = VoltarcStoreScoreBroker()

    @AppStorage(wrappedValue: 0, ForgeLaneGlyphs.appLaunchCount) private var appLaunchCount: Int
    @AppStorage(wrappedValue: Date.distantPast.timeIntervalSince1970, ForgeLaneGlyphs.lastRatingRequest)
    private var lastRatingRequest: Double
    @AppStorage(wrappedValue: 0, ForgeLaneGlyphs.ratingRequestCount) private var ratingRequestCount: Int

    private let minLaunchesBeforeRating = 2
    private let minDaysBetweenRequests = 1.0
    private let maxRatingRequests = 5
    private var hasShowedRating = false

    private init() {}

    func voltarcIncrementInAppReviewAppLaunchCount() {
        appLaunchCount += 1
    }

    func voltarcCanPresentInAppRatingRequest() -> Bool {
        let daysSinceLastRequest = Date().timeIntervalSince1970 - lastRatingRequest
        return appLaunchCount >= minLaunchesBeforeRating &&
            (daysSinceLastRequest / 86400) >= minDaysBetweenRequests &&
            ratingRequestCount < maxRatingRequests &&
            !hasShowedRating
    }

    func voltarcPresentInAppStoreReviewIfPossible() {
        guard let scene = UIApplication.shared.connectedScenes.first(where: {
            $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive
        }) as? UIWindowScene else { return }

        SKStoreReviewController.requestReview(in: scene)
        lastRatingRequest = Date().timeIntervalSince1970
        ratingRequestCount += 1
    }

    func voltarcRequestInAppReviewAfterEligibilityDelay() {
        guard voltarcCanPresentInAppRatingRequest() else { return }
        hasShowedRating = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.voltarcPresentInAppStoreReviewIfPossible()
        }
    }
}
