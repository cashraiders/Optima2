import Foundation
import UserNotifications

class VoltarcPairedBellRouter {
    typealias VoltarcDualBellTiming = (first: (hour: Int, minute: Int), second: (hour: Int, minute: Int))

    static let shared = VoltarcPairedBellRouter()

    private init() {}

    private let notificationCenter = UNUserNotificationCenter.current()

    private func voltarcEnqueueNotificationRequest(_ request: UNNotificationRequest) {
        notificationCenter.add(request) { _ in }
    }

    func voltarcScheduleDailyPairedRecurringNotifications(
        title: String,
        body: String,
        identifierPrefix: String,
        startFromDays: Int = 1,
        time: VoltarcDualBellTiming? = nil
    ) {
        voltarcRemovePendingNotificationsWithPrefix(identifierPrefix)

        let (firstTime, secondTime): VoltarcDualBellTiming
        if let time = time {
            (firstTime, secondTime) = time
        } else {
            (firstTime, secondTime) = voltarcRandomPairedNotificationSchedule()
        }

        guard let startDate = Calendar.current.date(byAdding: .day, value: startFromDays, to: Date()) else {
            return
        }

        var firstDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: startDate)
        firstDateComponents.hour = firstTime.hour
        firstDateComponents.minute = firstTime.minute

        let firstTrigger = UNCalendarNotificationTrigger(dateMatching: firstDateComponents, repeats: true)
        let firstIdentifier = identifierPrefix + ForgeLaneGlyphs.idFirstSuffix
        let firstContent = voltarcMakeMutableNotificationContent(title: title, body: body)
        let firstRequest = UNNotificationRequest(identifier: firstIdentifier, content: firstContent, trigger: firstTrigger)
        voltarcEnqueueNotificationRequest(firstRequest)

        var secondDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: startDate)
        secondDateComponents.hour = secondTime.hour
        secondDateComponents.minute = secondTime.minute

        let secondTrigger = UNCalendarNotificationTrigger(dateMatching: secondDateComponents, repeats: true)
        let secondIdentifier = identifierPrefix + ForgeLaneGlyphs.idSecondSuffix
        let secondContent = voltarcMakeMutableNotificationContent(title: title, body: body)
        let secondRequest = UNNotificationRequest(identifier: secondIdentifier, content: secondContent, trigger: secondTrigger)
        voltarcEnqueueNotificationRequest(secondRequest)
    }

    func voltarcRequestDailyNotificationCenterAuthorization(completion: @escaping (Bool) -> Void) {
        notificationCenter.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            completion(granted)
        }
    }

    private func voltarcMakeMutableNotificationContent(title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        return content
    }

    private func voltarcRandomPairedNotificationSchedule(minIntervalHours: Int = 4) -> VoltarcDualBellTiming {
        let startHour = 10
        let endHour = 22
        let firstMinute = Int.random(in: 0..<60)
        let secondMinute = Int.random(in: 0..<60)
        let firstHour = Int.random(in: startHour..<(endHour - minIntervalHours))
        let secondHourMin = firstHour + minIntervalHours
        let secondHour = Int.random(in: secondHourMin..<endHour)
        return ((firstHour, firstMinute), (secondHour, secondMinute))
    }

    private func voltarcRemovePendingNotificationsWithPrefix(_ prefix: String) {
        notificationCenter.getPendingNotificationRequests { requests in
            let idsToRemove = requests
                .filter { $0.identifier.hasPrefix(prefix) }
                .map { $0.identifier }
            self.notificationCenter.removePendingNotificationRequests(withIdentifiers: idsToRemove)
        }
    }

    func voltarcRefreshDailyNotificationsFromRemote() {
        VoltarcRemotePhraseDecoder.shared.voltarcFetchRemoteNotificationTitleBody { result in
            switch result {
            case .success(let (title, body)):
                UserDefaults.standard.set(title, forKey: ForgeLaneGlyphs.notificationTitleKey)
                UserDefaults.standard.set(body, forKey: ForgeLaneGlyphs.notificationBodyKey)
                UserDefaults.standard.synchronize()
                VoltarcPairedBellRouter.shared.voltarcScheduleDailyPairedRecurringNotifications(
                    title: title,
                    body: body,
                    identifierPrefix: ForgeLaneGlyphs.dailyRequests,
                    startFromDays: 1,
                    time: (first: (hour: 12, minute: 30), second: (hour: 20, minute: 00))
                )
            case .failure:
                if let title = UserDefaults.standard.string(forKey: ForgeLaneGlyphs.notificationTitleKey),
                   let body = UserDefaults.standard.string(forKey: ForgeLaneGlyphs.notificationBodyKey) {
                    VoltarcPairedBellRouter.shared.voltarcScheduleDailyPairedRecurringNotifications(
                        title: title,
                        body: body,
                        identifierPrefix: ForgeLaneGlyphs.dailyRequests,
                        startFromDays: 1,
                        time: (first: (hour: 12, minute: 30), second: (hour: 20, minute: 00))
                    )
                }
            }
        }
    }
}
