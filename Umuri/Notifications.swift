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

    /// Reschedule everything (muster weeks, bills, Thursday summary) from
    /// current data. Called on app open and, debounced, after data changes.
    static func rescheduleAllIfAuthorized(data: AppData) {
        UNUserNotificationCenter.current().getNotificationSettings { info in
            if info.authorizationStatus == .authorized {
                DispatchQueue.main.async { scheduleAll(data: data) }
            }
        }
    }

    static func scheduleAll(data: AppData) {
        let prep = data.muster.prepTasks.filter { $0.enabled }
            .reduce(0) { $0 + $1.minutes }
        scheduleMuster(settings: data.muster, prepMinutes: prep)
        scheduleBills(data: data)
        scheduleThursdaySummary(data: data)
        scheduleCarReminders(data: data)
    }

    /// Sleep / wake / departure warnings for the next four Saturdays, so a
    /// week without opening the app still has its alerts.
    static func scheduleMuster(settings: MusterSettings, prepMinutes: Int) {
        let center = UNUserNotificationCenter.current()
        var ids: [String] = []
        for week in 0..<4 {
            ids += ["umuri.sleep.\(week)", "umuri.wake.\(week)",
                    "umuri.depart.\(week)"]
        }
        ids += ["umuri.sleep", "umuri.wake", "umuri.depart"] // legacy ids
        center.removePendingNotificationRequests(withIdentifiers: ids)

        let travel = settings.effectiveTravelMinutes
        let first = TimeFmt.nextSaturday(minutes: settings.startMinutes)
        for week in 0..<4 {
            let musterDate = first.addingTimeInterval(Double(week) * 7 * 86400)
            let departure = musterDate.addingTimeInterval(
                -Double(travel + settings.bufferMinutes) * 60)
            let wake: Date
            if settings.wakeManual {
                let cal = Calendar.current
                var comps = cal.dateComponents([.year, .month, .day],
                                               from: departure)
                comps.hour = settings.manualWakeMinutes / 60
                comps.minute = settings.manualWakeMinutes % 60
                var w = cal.date(from: comps) ?? departure
                if w > departure {
                    w = cal.date(byAdding: .day, value: -1, to: w) ?? w
                }
                wake = w
            } else {
                wake = departure.addingTimeInterval(-Double(prepMinutes) * 60)
            }
            let sleep = wake.addingTimeInterval(-Double(5 * 90 + 15) * 60)
            schedule(id: "umuri.sleep.\(week)", date: sleep,
                     title: "وقت النوم",
                     body: "نام الحين عشان تصحى مرتاح قبل التحضير.")
            schedule(id: "umuri.wake.\(week)", date: wake,
                     title: "قومة وتجهيز",
                     body: "ابدأ تجهيزك، انطلاقك \(TimeFmt.twelve(settings.startMinutes - travel - settings.bufferMinutes)).")
            schedule(id: "umuri.depart.\(week)",
                     date: departure.addingTimeInterval(-15 * 60),
                     title: "الانطلاق بعد ربع ساعة",
                     body: "جهّز أغراضك واطلع على الخط.")
        }
    }

    /// One reminder per active bill before its due date (9am on the
    /// prompt day, or tomorrow morning when that day already passed).
    static func scheduleBills(data: AppData) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let old = requests.map { $0.identifier }
                .filter { $0.hasPrefix("umuri.bill.") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            let cal = Calendar.current
            for bill in data.bills where bill.active && !bill.isSinkingFund
                && !(data.vacationMode && bill.pauseInVacation) {
                let due = bill.effectiveNextDue
                var fire = cal.date(byAdding: .day,
                                    value: -max(bill.autoPromptBeforeDays, 0),
                                    to: due) ?? due
                fire = cal.date(bySettingHour: 9, minute: 0, second: 0,
                                of: fire) ?? fire
                if fire <= Date() {
                    guard due >= cal.startOfDay(for: Date()) else { continue }
                    let tomorrow = cal.date(byAdding: .day, value: 1,
                                            to: Date()) ?? Date()
                    fire = cal.date(bySettingHour: 9, minute: 0, second: 0,
                                    of: tomorrow) ?? tomorrow
                    if fire > due.addingTimeInterval(12 * 3600) { continue }
                }
                let daysAtFire = cal.dateComponents(
                    [.day], from: cal.startOfDay(for: fire), to: due).day ?? 0
                let when = daysAtFire < 0 ? "متأخرة \(abs(daysAtFire)) يوم"
                    : (daysAtFire == 0 ? "تستحق اليوم" : "تستحق بعد \(daysAtFire) يوم")
                schedule(id: "umuri.bill.\(bill.id)", date: fire,
                         title: "فاتورة \(bill.name)",
                         body: "\(Money.fmt(bill.amount)) · \(when).")
            }
        }
    }

    /// 14-day and 3-day reminders for car insurance, inspection, and registration.
    static func scheduleCarReminders(data: AppData) {
        let center = UNUserNotificationCenter.current()
        let ids = [
            "umuri.car.ins.14", "umuri.car.ins.3",
            "umuri.car.insp.14", "umuri.car.insp.3",
            "umuri.car.reg.14", "umuri.car.reg.3"
        ]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard data.car.enabled else { return }
        let cal = Calendar.current
        let items: [(String, String, Date?)] = [
            ("ins", "تأمين السيارة", data.car.insuranceExpiry),
            ("insp", "الفحص الدوري للسيارة", data.car.inspectionExpiry),
            ("reg", "استمارة السيارة", data.car.registrationExpiry)
        ]
        for (key, label, expiry) in items {
            guard let expiry else { continue }
            for lead in [14, 3] {
                guard let day = cal.date(byAdding: .day, value: -lead, to: expiry),
                      let fire = cal.date(bySettingHour: 9, minute: 0, second: 0,
                                          of: day) else { continue }
                schedule(id: "umuri.car.\(key).\(lead)", date: fire,
                         title: label,
                         body: "ينتهي \(label) بعد \(lead) يوم.")
            }
        }
    }

    /// Thursday 6pm summary: bills due, weekend money, departure time.
    static func scheduleThursdaySummary(data: AppData) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(
            withIdentifiers: ["umuri.thursday"])
        guard data.thursdaySummaryEnabled else { return }
        let cal = Calendar.current
        var day = cal.startOfDay(for: Date())
        for _ in 0..<8 {
            if cal.component(.weekday, from: day) == 5,
               let fire = cal.date(bySettingHour: 18, minute: 0, second: 0,
                                   of: day), fire > Date() {
                let due = data.bills.filter {
                    $0.active && !$0.isSinkingFund && $0.daysUntilDue <= 7
                }
                let dueText = due.isEmpty
                    ? "ما عليك فواتير مستحقة هالأسبوع"
                    : "فواتير مستحقة: " + due.map {
                        "\($0.name) \(Money.fmt($0.amount))"
                      }.joined(separator: "، ")
                let departure = data.muster.startMinutes
                    - data.muster.effectiveTravelMinutes - data.muster.bufferMinutes
                let body = dueText
                    + ". متاح الويكند \(Money.fmt(data.safeAvailable))"
                    + " وسقف يومك \(Money.fmt(data.spendTodayHeadline))."
                    + " انطلاقك السبت \(TimeFmt.twelve(departure))."
                schedule(id: "umuri.thursday", date: fire,
                         title: "ملخص الخميس", body: body)
                return
            }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
        }
    }

    /// Immediate alert when a category budget crosses 80% (or 100%).
    static func categoryBudgetAlert(category: String, spent: Double,
                                    limit: Double) {
        guard limit > 0 else { return }
        let pct = Int(spent / limit * 100)
        let content = UNMutableNotificationContent()
        content.title = pct >= 100 ? "تجاوزت ميزانية \(category)"
                                   : "قربت من ميزانية \(category)"
        content.body = "صرفت \(Money.fmt(spent)) من \(Money.fmt(limit)) "
            + "(\(pct)٪) هالشهر."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1,
                                                        repeats: false)
        let request = UNNotificationRequest(
            identifier: "umuri.budget.\(category).\(pct >= 100 ? 100 : 80)",
            content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private static func schedule(id: String, date: Date, title: String,
                                 body: String) {
        guard date > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps,
                                                    repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
