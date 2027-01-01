import UIKit
import SwiftUI

struct MusterView: View {
    @EnvironmentObject var store: Store
    @State private var pastedFirstLine: String? = nil
    @State private var candidates: [MusterCandidate] = []
    @State private var parseFailed = false
    @State private var manualText = ""
    @State private var sleepWakeHour: Int? = nil
    @State private var newCheckTitle = ""
    @FocusState private var manualFocused: Bool

    private var s: MusterSettings { store.data.muster }
    private var prepMinutes: Int {
        s.prepTasks.filter { $0.enabled }.reduce(0) { $0 + $1.minutes }
    }
    private var departureMinutes: Int {
        s.startMinutes - s.effectiveTravelMinutes - s.bufferMinutes
    }
    private var latestMinutes: Int {
        s.startMinutes - s.effectiveTravelMinutes
    }
    private var wakeMinutes: Int {
        s.wakeManual ? s.manualWakeMinutes : departureMinutes - prepMinutes
    }
    private var musterDate: Date { TimeFmt.nextSaturday(minutes: s.startMinutes) }
    private var departureDate: Date {
        musterDate.addingTimeInterval(-Double(s.effectiveTravelMinutes + s.bufferMinutes) * 60)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroCard
                    pasteCard
                    timelineCard
                    planCard
                    sleepCard
                    settingsCard
                    checklistCard
                    historyCard
                }
                .padding(16)
            }
            .keyboardDone()
            .screenBG()
            .navigationTitle("التحضير")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { manualText = TimeFmt.hm(s.startMinutes) }
        }
    }

    // MARK: hero: countdown + the four times that matter

    private var heroCard: some View {
        VStack(spacing: 14) {
            HStack {
                Label("تحضير السبت", systemImage: "shield.lefthalf.filled")
                    .font(.headline).foregroundStyle(DS.onHero)
                Spacer()
                Text(verbatim: TimeFmt.hm(s.startMinutes) + " – " + TimeFmt.hm(s.endMinutes))
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit().foregroundStyle(DS.onHeroGold)
            }
            TimelineView(.periodic(from: Date(), by: 30)) { context in
                let remainingSecs = max(departureDate.timeIntervalSince(context.date), 0)
                let ringProgress = 1.0 - min(remainingSecs / (24 * 3600), 1.0)
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("باقي على انطلاقك")
                            .font(.caption).foregroundStyle(DS.onHeroMuted)
                        Text(TimeFmt.countdown(to: departureDate, from: context.date))
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .monospacedDigit().foregroundStyle(DS.onHero)
                            .contentTransition(.numericText())
                    }
                    Spacer()
                    PrecisionGaugeRing(progress: ringProgress,
                                       tint: DS.onHeroGold,
                                       size: 68) {
                        Image(systemName: "car.fill")
                            .font(.subheadline)
                            .foregroundStyle(DS.onHeroGold)
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: 14) {
                StatBlock(label: "الاستيقاظ", value: TimeFmt.twelve(wakeMinutes),
                          color: DS.onHero, onHero: true)
                StatBlock(label: "الانطلاق المثالي",
                          value: TimeFmt.twelve(departureMinutes),
                          color: DS.onHeroGold, onHero: true)
                StatBlock(label: "آخر انطلاق",
                          value: TimeFmt.twelve(latestMinutes),
                          color: DS.riskColorOnHero(.danger), onHero: true)
                StatBlock(label: "التحضير", value: TimeFmt.twelve(s.startMinutes),
                          color: DS.onHero, onHero: true)
            }
            HStack(spacing: 8) {
                trafficChip("طريق عادي", extra: 0)
                trafficChip("+15د زحمة", extra: 15)
                trafficChip("+30د ظرف", extra: 30)
            }
            Button {
                openMaps()
            } label: {
                Label("الزحمة والطريق الآن", systemImage: "map.fill")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                        .fill(DS.onHero.opacity(0.10)))
                    .foregroundStyle(DS.onHeroGold)
                    .overlay(RoundedRectangle(cornerRadius: DS.controlRadius)
                        .stroke(DS.onHeroGold.opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .heroCard()
    }

    private func trafficChip(_ title: String, extra: Int) -> some View {
        let active = s.extraTrafficMinutes == extra
        return Button {
            Haptics.tap()
            store.data.muster.extraTrafficMinutes = extra
            rescheduleNotifications()
        } label: {
            Text(title)
                .font(.caption.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(Capsule().fill(active ? DS.onHeroGold : DS.onHero.opacity(0.1)))
                .foregroundStyle(active ? DS.heroDeep : DS.onHeroMuted)
        }
        .buttonStyle(.plain)
    }

    // MARK: paste message (no keyboard, first line only)

    private var pasteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "وقت التحضير من الرسالة")
            Text("الصق الرسالة ونقرأ وقت التحضير بس، بدون ما تظهر كاملة.")
                .font(.subheadline).foregroundStyle(DS.muted)

            if let firstLine = pastedFirstLine {
                HStack(spacing: 10) {
                    Image(systemName: "doc.text.fill").foregroundStyle(DS.gold)
                    Text(firstLine)
                        .font(.subheadline).foregroundStyle(DS.beige)
                        .lineLimit(1)
                    Spacer()
                    if !parseFailed {
                        Text(verbatim: TimeFmt.hm(s.startMinutes))
                            .font(.headline).monospacedDigit()
                            .foregroundStyle(DS.emerald)
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
            }

            HStack(spacing: 12) {
                Button {
                    pasteFromClipboard()
                } label: {
                    Label("لصق", systemImage: "doc.on.clipboard.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.gold))
                        .foregroundStyle(DS.onGold)
                }
                .buttonStyle(.plain)
                Button {
                    clearPaste()
                } label: {
                    Label("مسح", systemImage: "trash")
                        .font(.headline)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                        .foregroundStyle(DS.beige)
                }
                .buttonStyle(.plain)
            }

            if parseFailed {
                Label("ما لقينا وقت تحضير واضح بالرسالة، حطه يدوياً تحت",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline).foregroundStyle(DS.amber)
            }

            // Only shown when the message is ambiguous.
            if candidates.count > 1 {
                Text("لقينا أكثر من وقت، اختر وقتك:")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
                ForEach(candidates) { c in
                    candidateRow(c)
                }
            }

            Divider().overlay(DS.line)

            // Manual time, compact.
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("أو حطه يدوياً").font(.caption).foregroundStyle(DS.muted)
                    Text(verbatim: "السبت " + TimeFmt.twelve(s.startMinutes))
                        .font(.headline).foregroundStyle(DS.gold)
                }
                Spacer()
                TextField("2000", text: $manualText)
                    .keyboardType(.numberPad)
                    .focused($manualFocused)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(DS.beige)
                    .multilineTextAlignment(.center)
                    .frame(width: 110)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    // Typing never applies a half-entered time; only a
                    // complete HHMM on submit / focus loss is applied.
                    .onChange(of: manualText) { _, new in
                        let digits = ArabicText.normalizeDigits(new)
                            .filter { $0.isNumber }
                        let capped = String(digits.prefix(4))
                        if capped != new { manualText = capped }
                    }
                    .onSubmit { applyManual(manualText) }
                    .onChange(of: manualFocused) { _, focused in
                        if !focused { applyManual(manualText) }
                    }
                Button("طبّق") { applyManual(manualText) }
                    .font(.subheadline.weight(.bold)).foregroundStyle(DS.gold)
            }
        }
        .card()
    }

    private func candidateRow(_ c: MusterCandidate) -> some View {
        Button {
            applyMusterTime(start: c.startMinutes, end: c.endMinutes)
            Haptics.success()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: TimeFmt.hm(c.startMinutes)
                         + (c.endMinutes.map { " – " + TimeFmt.hm($0) } ?? "")
                         + " · " + TimeFmt.twelve(c.startMinutes))
                        .font(.headline).monospacedDigit()
                        .foregroundStyle(DS.beige)
                    Text(c.sentence)
                        .font(.caption).foregroundStyle(DS.muted)
                        .lineLimit(1)
                }
                Spacer()
                Text(c.isMain ? "وقتك" : "تأكد قبل تختاره")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill(
                        (c.isMain ? DS.emerald : DS.amber).opacity(0.2)))
                    .foregroundStyle(c.isMain ? DS.emerald : DS.amber)
                if s.startMinutes == c.startMinutes {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DS.gold)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func openMaps() {
        let trimmed = s.destinationQuery.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            store.showToast("حط وجهة التحضير أول من الإعدادات")
            return
        }
        let query = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if s.preferredMapsApp == "google",
           let url = URL(string: "comgooglemaps://?daddr=" + query + "&directionsmode=driving"),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
            return
        }
        if s.preferredMapsApp == "waze",
           let url = URL(string: "waze://?q=" + query + "&navigate=yes"),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
            return
        }
        if let url = URL(string: "maps://?daddr=" + query) {
            UIApplication.shared.open(url)
        }
    }

    private func shortHour(_ h: Int) -> String {
        if h < 12 { return "\(h) ص" }
        if h == 12 { return "12 م" }
        return "\(h - 12) م"
    }

    private func rescheduleNotifications() {
        Notifier.rescheduleIfAuthorized(settings: store.data.muster,
                                        prepMinutes: prepMinutes)
    }

    /// Apply a muster time from paste/manual, log it, refresh notifications.
    private func applyMusterTime(start: Int, end: Int?) {
        let duration = max(s.endMinutes - s.startMinutes, 1)
        store.data.muster.startMinutes = start
        store.data.muster.endMinutes = end ?? (start + duration)
        manualText = TimeFmt.hm(start)
        var history = store.data.muster.history
        history.insert(MusterLog(startMinutes: start, endMinutes: end), at: 0)
        store.data.muster.history = Array(history.prefix(10))
        rescheduleNotifications()
    }

    private func pasteFromClipboard() {
        let raw = UIPasteboard.general.string ?? ""
        let first = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        pastedFirstLine = first.isEmpty ? "رسالة ملصوقة" : first
        candidates = MusterParser.parse(raw)
        parseFailed = candidates.isEmpty
        let mains = candidates.filter { $0.isMain }
        if mains.count == 1, let only = mains.first {
            applyMusterTime(start: only.startMinutes, end: only.endMinutes)
            Haptics.success()
        } else if candidates.count == 1, let only = candidates.first {
            applyMusterTime(start: only.startMinutes, end: only.endMinutes)
            Haptics.success()
        }
    }

    private func clearPaste() {
        pastedFirstLine = nil
        candidates = []
        parseFailed = false
        Haptics.tap()
    }

    private func applyManual(_ text: String) {
        let digits = ArabicText.normalizeDigits(text).filter { $0.isNumber }
        guard digits.count == 3 || digits.count == 4,
              let v = Int(digits) else {
            manualText = TimeFmt.hm(s.startMinutes)
            return
        }
        let h = v / 100
        let m = v % 100
        guard h < 24, m < 60 else {
            manualText = TimeFmt.hm(s.startMinutes)
            return
        }
        // Preserve the existing window length (e.g. an end time read from
        // the message) instead of overwriting it with start + 30.
        let newStart = h * 60 + m
        if newStart != s.startMinutes {
            applyMusterTime(start: newStart, end: nil)
        } else {
            manualText = TimeFmt.hm(newStart)
        }
    }

    // MARK: plan: wake + prep tasks (folded)

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "خطتك")
            HStack(spacing: 12) {
                StatBlock(label: "اصحى الساعة", value: TimeFmt.twelve(wakeMinutes),
                          color: DS.gold)
                StatBlock(label: "انطلق", value: TimeFmt.twelve(departureMinutes))
                StatBlock(label: "آخر انطلاق", value: TimeFmt.twelve(latestMinutes),
                          color: DS.orange)
            }

            TacticalSegmentedControl(selection: Binding(
                get: { s.wakeManual },
                set: {
                    store.data.muster.wakeManual = $0
                    rescheduleNotifications()
                }), options: [
                (false, "استيقاظ تلقائي"),
                (true, "أصحى الساعة كذا")
            ])

            if s.wakeManual {
                DatePicker("وقت الاستيقاظ", selection: Binding(
                    get: {
                        Calendar.current.date(
                            bySettingHour: s.manualWakeMinutes / 60,
                            minute: s.manualWakeMinutes % 60, second: 0,
                            of: Date()) ?? Date()
                    },
                    set: { date in
                        let comps = Calendar.current.dateComponents(
                            [.hour, .minute], from: date)
                        store.data.muster.manualWakeMinutes =
                            (comps.hour ?? 13) * 60 + (comps.minute ?? 0)
                        rescheduleNotifications()
                    }), displayedComponents: [.hourAndMinute])
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                wakeFeedback
                Button {
                    store.data.muster.wakeManual = false
                    rescheduleNotifications()
                    Haptics.tap()
                } label: {
                    Label("إلغاء اليدوي والرجوع للتلقائي", systemImage: "xmark.circle.fill")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .fill(DS.red.opacity(0.15)))
                        .foregroundStyle(DS.red)
                }
                .buttonStyle(.plain)
            }

            DisclosureGroup {
                VStack(alignment: .leading, spacing: 10) {
                    Text("اختر مهامك بنفسك، ما تتفعل من الرسالة. مجموعها \(TimeFmt.duration(prepMinutes)).")
                        .font(.caption).foregroundStyle(DS.muted)
                    FlowChips(tasks: s.prepTasks) { task in
                        if let i = store.data.muster.prepTasks
                            .firstIndex(where: { $0.id == task.id }) {
                            store.data.muster.prepTasks[i].enabled.toggle()
                        }
                    }
                }
                .padding(.top, 8)
            } label: {
                Label("مهام التجهيز قبل الانطلاق", systemImage: "checklist")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
            }
            .tint(DS.gold)
        }
        .card()
    }

    private var wakeFeedback: some View {
        var available = departureMinutes - s.manualWakeMinutes
        if available < -720 { available += 1440 }
        return Group {
            if available >= prepMinutes {
                Label("وقتك يكفي مهامك ويزيد \(TimeFmt.duration(available - prepMinutes))",
                      systemImage: "checkmark.circle.fill")
                    .font(.subheadline).foregroundStyle(DS.emerald)
            } else {
                Label("ناقصك \(TimeFmt.duration(prepMinutes - available)) عن مهامك",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline).foregroundStyle(DS.orange)
            }
        }
    }

    // MARK: sleep

    private var sleepCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "النوم")
            Text("محسوبة على استيقاظك \(TimeFmt.twelve(wakeMinutes)) مع ربع ساعة للغفو.")
                .font(.caption).foregroundStyle(DS.muted)
            HStack(spacing: 12) {
                sleepOption(cycles: 6, title: "نوم مشبع", wake: wakeMinutes)
                sleepOption(cycles: 5, title: "نوم كافي", wake: wakeMinutes)
                sleepOption(cycles: 4, title: "الحد الأدنى", wake: wakeMinutes)
            }
            Divider().overlay(DS.line)
            HStack {
                Text("أبي أصحى الساعة:").font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.beige)
                Spacer()
                if sleepWakeHour != nil {
                    Button("إلغاء") {
                        sleepWakeHour = nil
                        Haptics.tap()
                    }
                    .font(.subheadline.weight(.bold)).foregroundStyle(DS.red)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([10, 11, 12, 13, 14], id: \.self) { h in
                        Chip(title: shortHour(h),
                             selected: sleepWakeHour == h) {
                            // Tapping the selected hour again cancels it.
                            sleepWakeHour = (sleepWakeHour == h) ? nil : h
                        }
                    }
                }
            }
            if let h = sleepWakeHour {
                HStack(spacing: 12) {
                    StatBlock(label: "نام (5 دورات)",
                              value: TimeFmt.twelve(h * 60 - 5 * 90 - 15), color: DS.gold)
                    StatBlock(label: "نام (6 دورات)",
                              value: TimeFmt.twelve(h * 60 - 6 * 90 - 15))
                }
            }
        }
        .card()
    }

    private func sleepOption(cycles: Int, title: String, wake: Int) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(DS.muted)
            Text(TimeFmt.twelve(wake - cycles * 90 - 15))
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(DS.beige)
            Text("\(cycles) دورات").font(.caption2).foregroundStyle(DS.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
    }

    // MARK: live Saturday timeline

    private var timelineCard: some View {
        let sleepMinutes = wakeMinutes - 5 * 90 - 15
        let stages: [(title: String, minutes: Int, icon: String)] = [
            ("النوم المقترح", sleepMinutes, "moon.fill"),
            ("الاستيقاظ والتجهيز", wakeMinutes, "alarm.fill"),
            ("الانطلاق المثالي", departureMinutes, "car.fill"),
            ("آخر انطلاق", latestMinutes, "exclamationmark.triangle.fill"),
            ("وقت التحضير", s.startMinutes, "shield.lefthalf.filled")
        ]
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "مسار السبت")
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                VStack(spacing: 0) {
                    ForEach(Array(stages.enumerated()), id: \.offset) { pair in
                        timelineRow(stage: pair.element,
                                    isNext: isNextStage(index: pair.offset,
                                                        stages: stages,
                                                        now: context.date),
                                    isLast: pair.offset == stages.count - 1)
                    }
                }
            }
        }
        .card()
    }

    private func stageDate(minutes: Int) -> Date {
        musterDate.addingTimeInterval(Double(minutes - s.startMinutes) * 60)
    }

    private func isNextStage(index: Int,
                             stages: [(title: String, minutes: Int, icon: String)],
                             now: Date) -> Bool {
        for (i, stage) in stages.enumerated() {
            if stageDate(minutes: stage.minutes) > now {
                return i == index
            }
        }
        return index == stages.count - 1
    }

    private func timelineRow(stage: (title: String, minutes: Int, icon: String),
                             isNext: Bool, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(isNext ? DS.gold : DS.surface2)
                        .frame(width: 34, height: 34)
                    Image(systemName: stage.icon)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isNext
                                         ? DS.onGold : DS.muted)
                }
                if !isLast {
                    Rectangle()
                        .fill(isNext ? DS.gold.opacity(0.6) : DS.line)
                        .frame(width: 2, height: 26)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(stage.title)
                        .font(.headline)
                        .foregroundStyle(isNext ? DS.gold : DS.beige)
                    if isNext {
                        Text("الجاي")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Capsule().fill(DS.gold.opacity(0.2)))
                            .foregroundStyle(DS.gold)
                    }
                }
                Text(verbatim: TimeFmt.twelve(stage.minutes)
                     + " · " + TimeFmt.hm(stage.minutes))
                    .font(.subheadline).monospacedDigit()
                    .foregroundStyle(DS.muted)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    // MARK: muster history archive

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 8) {
                    if s.history.isEmpty {
                        Text("لسا ما فيه تحضيرات مسجلة، يبدأ الأرشيف من أول رسالة تلصقها.")
                            .font(.subheadline).foregroundStyle(DS.muted)
                    } else {
                        ForEach(s.history) { log in
                            HStack(spacing: 10) {
                                Image(systemName: "shield.lefthalf.filled")
                                    .foregroundStyle(DS.gold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: "تحضير "
                                         + TimeFmt.hm(log.startMinutes)
                                         + (log.endMinutes.map {
                                             " – " + TimeFmt.hm($0)
                                           } ?? ""))
                                        .foregroundStyle(DS.beige)
                                        .monospacedDigit()
                                    Text(log.date.formatted(
                                        date: .abbreviated, time: .omitted))
                                        .font(.caption).foregroundStyle(DS.muted)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 4)
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .padding(.top, 10)
            } label: {
                Label("أرشيف التحضير", systemImage: "archivebox.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
            }
            .tint(DS.gold)
        }
        .card()
    }

    // MARK: road settings + notifications (quiet, folded)

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 14) {
                    stepperRow(title: "مدة السفر", value: s.travelMinutes, step: 10) {
                        store.data.muster.travelMinutes = max(0, $0)
                        rescheduleNotifications()
                    }
                    stepperRow(title: "احتياط الطريق", value: s.bufferMinutes, step: 15) {
                        store.data.muster.bufferMinutes = max(0, $0)
                        rescheduleNotifications()
                    }
                    Button("استعادة الافتراضي (ساعتين و20 + احتياط 30)") {
                        store.data.muster.travelMinutes = 140
                        store.data.muster.bufferMinutes = 30
                        rescheduleNotifications()
                    }
                    .font(.subheadline).foregroundStyle(DS.gold)
                }
                .padding(.top, 10)
            } label: {
                Label("إعدادات الطريق", systemImage: "car.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
            }
            .tint(DS.gold)

            Button {
                Notifier.requestPermission()
                Notifier.scheduleMuster(settings: s, prepMinutes: prepMinutes)
                Haptics.success()
                store.showToast("فعّلنا تنبيهات النوم والاستيقاظ والانطلاق")
            } label: {
                Label("تنبيهات النوم والانطلاق", systemImage: "bell.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    .foregroundStyle(DS.beige)
            }
            .buttonStyle(.plain)
        }
        .card()
    }

    private func stepperRow(title: String, value: Int, step: Int,
                            set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(DS.beige)
                Text(TimeFmt.duration(value)).font(.caption).foregroundStyle(DS.muted)
            }
            Spacer()
            Button { set(value - step); Haptics.tap() } label: {
                Image(systemName: "minus.circle.fill").font(.title2)
                    .foregroundStyle(DS.muted)
            }
            .accessibilityLabel("إنقاص \(title)")
            Text("\(value) د").monospacedDigit().foregroundStyle(DS.beige)
                .frame(width: 64)
            Button { set(value + step); Haptics.tap() } label: {
                Image(systemName: "plus.circle.fill").font(.title2)
                    .foregroundStyle(DS.gold)
            }
            .accessibilityLabel("زيادة \(title)")
        }
    }

    // MARK: checklist (secondary, folded)

    private var checklistCard: some View {
        let done = s.checklist.filter { $0.done }.count
        return VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 10) {
                    TacticalProgressBar(value: s.checklist.isEmpty ? 0
                                        : Double(done) / Double(s.checklist.count),
                                        tint: DS.gold, height: 7)
                    ForEach(s.checklist) { item in
                        HStack(spacing: 12) {
                            Button {
                                if let i = store.data.muster.checklist
                                    .firstIndex(where: { $0.id == item.id }) {
                                    store.data.muster.checklist[i].done.toggle()
                                    Haptics.tap()
                                }
                            } label: {
                                Image(systemName: item.done
                                      ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(item.done ? DS.emerald : DS.muted)
                            }
                            Text(item.title)
                                .foregroundStyle(item.done ? DS.muted : DS.beige)
                                .strikethrough(item.done)
                            Spacer()
                            if item.custom {
                                Button(role: .destructive) {
                                    store.data.muster.checklist
                                        .removeAll { $0.id == item.id }
                                } label: { Image(systemName: "trash") }
                            }
                        }
                    }
                    HStack(spacing: 10) {
                        TextField("غرض زيادة", text: $newCheckTitle)
                            .foregroundStyle(DS.beige).padding(10)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        Button("أضف") {
                            let clean = newCheckTitle.trimmingCharacters(in: .whitespaces)
                            guard !clean.isEmpty else { return }
                            store.data.muster.checklist.append(
                                CheckItem(title: clean, custom: true))
                            newCheckTitle = ""
                        }
                        .font(.subheadline.weight(.bold)).foregroundStyle(DS.gold)
                    }
                    Button("تصفير للأسبوع الجاي") {
                        for i in store.data.muster.checklist.indices {
                            store.data.muster.checklist[i].done = false
                        }
                    }
                    .font(.subheadline).foregroundStyle(DS.gold)
                }
                .padding(.top, 10)
            } label: {
                HStack {
                    Label("قائمة التفقد", systemImage: "list.bullet.clipboard")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
                    Spacer()
                    Text(verbatim: "\(done)/\(s.checklist.count)")
                        .font(.caption).monospacedDigit().foregroundStyle(DS.muted)
                }
            }
            .tint(DS.gold)
        }
        .card()
    }
}

/// Simple wrapping chip layout for preparation tasks.
struct FlowChips: View {
    let tasks: [PrepTask]
    let toggle: (PrepTask) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)],
                  alignment: .leading, spacing: 8) {
            ForEach(tasks) { task in
                Chip(title: "\(task.title) · \(task.minutes)د",
                     selected: task.enabled) { toggle(task) }
            }
        }
    }
}
