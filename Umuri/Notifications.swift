import Foundation
import UserNotifications

enum Notifier {
    static func requestPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// Quietly reschedule after a settings change, only if the user has
    /// already granted notification permission (never prompts here).
    static func rescheduleIfAuthorized(settings: MusterSettings, prepMinutes: Int) {
        UNUserNotificationCenter.current().getNotificationSettings { info in
            if info.authorizationStatus == .authorized {
                DispatchQueue.main.async {
                    scheduleMuster(settings: settings, prepMinutes: prepMinutes)
                }
            }
        }
    }

    /// Schedule sleep / wake / departure-warning notifications for the next muster.
    static func scheduleMuster(settings: MusterSettings, prepMinutes: Int) {
        let center = UNUserNotificationCenter.current()
        let ids = ["umuri.sleep", "umuri.wake", "umuri.depart"]
        center.removePendingNotificationRequests(withIdentifiers: ids)

        let musterDate = TimeFmt.nextSaturday(minutes: settings.startMinutes)
        let departure = musterDate.addingTimeInterval(
            -Double(settings.travelMinutes + settings.bufferMinutes) * 60)
        let wake: Date
        if settings.wakeManual {
            let cal = Calendar.current
            var comps = cal.dateComponents([.year, .month, .day], from: departure)
            comps.hour = settings.manualWakeMinutes / 60
            comps.minute = settings.manualWakeMinutes % 60
            var w = cal.date(from: comps) ?? departure
            if w > departure { w = cal.date(byAdding: .day, value: -1, to: w) ?? w }
            wake = w
        } else {
            wake = departure.addingTimeInterval(-Double(prepMinutes) * 60)
        }
        let sleep = wake.addingTimeInterval(-Double(5 * 90 + 15) * 60)

        schedule(id: "umuri.sleep", date: sleep,
                 title: "وقت النوم", body: "نام الحين عشان تصحى مرتاح قبل التحضير.")
        schedule(id: "umuri.wake", date: wake,
                 title: "قومة وتجهيز", body: "ابدأ تجهيزك، انطلاقك \(TimeFmt.twelve(settings.startMinutes - settings.travelMinutes - settings.bufferMinutes)).")
        schedule(id: "umuri.depart", date: departure.addingTimeInterval(-15 * 60),
                 title: "الانطلاق بعد ربع ساعة", body: "جهّز أغراضك واطلع على الخط.")
    }

    private static func schedule(id: String, date: Date, title: String, body: String) {
        guard date > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
