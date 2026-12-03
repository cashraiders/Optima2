import UIKit
import UserNotifications

public class VoltarcAppLifecycleAnchor: NSObject, UIApplicationDelegate {
    public func application(
        _ app: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        voltarcPrepareUserNotificationCenter(app)
        VoltarcStoreScoreBroker.shared.voltarcIncrementInAppReviewAppLaunchCount()
        app.registerForRemoteNotifications()
        return true
    }

    private func voltarcPrepareUserNotificationCenter(_ application: UIApplication) {
        UNUserNotificationCenter.current().delegate = self
        let notePerms: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(
            options: notePerms,
            completionHandler: { _, _ in }
        )
    }

    public func application(
        _ app: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken fcmToken: Data
    ) {
        let format = ForgeLaneGlyphs.hexByteFormat
        let tokenParts = fcmToken.map { data in String(format: format, data) }
        let token = tokenParts.joined()
        UserDefaults.standard.set(token, forKey: ForgeLaneGlyphs.deviceToken)
    }

    public func application(
        _ app: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {}
}

extension VoltarcAppLifecycleAnchor: UNUserNotificationCenterDelegate {
    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
