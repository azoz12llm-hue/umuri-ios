import UIKit
import SwiftUI

struct MusterView: View {
    @EnvironmentObject var store: Store
    @State private var messageText = ""
    @State private var candidates: [MusterCandidate] = []
    @State private var parseFailed = false
    @State private var manualText = ""
    @State private var sleepWakeText = ""
    @State private var newCheckTitle = ""
    @State private var newTaskTitle = ""
    @State private var newTaskMinutes: Double = 30

    private var s: MusterSettings { store.data.muster }
    private var prepMinutes: Int {
        s.prepTasks.filter { $0.enabled }.reduce(0) { $0 + $1.minutes }
    }
    private var departureMinutes: Int { s.startMinutes - s.travelMinutes - s.bufferMinutes }
    private var latestMinutes: Int { s.startMinutes - s.travelMinutes }
    private var wakeMinutes: Int {
        s.wakeManual ? s.manualWakeMinutes : departureMinutes - prepMinutes
    }
    private var musterDate: Date { TimeFmt.nextSaturday(minutes: s.startMinutes) }
    private var departureDate: Date {
        musterDate.addingTimeInterval(-Double(s.travelMinutes + s.bufferMinutes) * 60)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    countdownCard
                    parserCard
                    manualCard
                    roadCard
                    prepCard
                    sleepCard
                    timelineCard
                    checklistCard
                    GoldButton(title: "فعّل تنبيهات النوم والانطلاق", icon: "bell.fill") {
                        Notifier.requestPermission()
                        Notifier.scheduleMuster(settings: s, prepMinutes: prepMinutes)
                        Haptics.success()
                    }
                }
                .padding(16)
            }
            .screenBG()
            .navigationTitle("التحضير")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: countdown + key times

    private var countdownCard: some View {
        VStack(spacing: 12) {
            HStack {
                Label("تحضير السبت", systemImage: "shield.lefthalf.filled")
                    .font(.headline).foregroundStyle(DS.beige)
                Spacer()
                Text("\(TimeFmt.hm(s.startMinutes)) – \(TimeFmt.hm(s.endMinutes))")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit().foregroundStyle(DS.gold)
            }
            TimelineView(.periodic(from: Date(), by: 30)) { context in
                VStack(spacing: 4) {
                    Text("باقي على انطلاقك")
                        .font(.caption).foregroundStyle(DS.muted)
                    Text(TimeFmt.countdown(to: departureDate, from: context.date))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit().foregroundStyle(DS.beige)
                }
                .frame(maxWidth: .infinity)
            }
            HStack(spacing: 12) {
                StatBlock(label: "الاستيقاظ", value: TimeFmt.twelve(wakeMinutes))
                StatBlock(label: "الانطلاق المثالي",
                          value: TimeFmt.twelve(departureMinutes), color: DS.gold)
                StatBlock(label: "آخر انطلاق",
                          value: TimeFmt.twelve(latestMinutes), color: DS.orange)
                StatBlock(label: "التحضير", value: TimeFmt.twelve(s.startMinutes))
            }
        }
        .card()
    }

    // MARK: message parser (timing only)

    private var parserCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "الصق رسالة التحضير")
            Text("نقرأ وقت التحضير بس، وباقي الرسالة ما يهمنا.")
                .font(.subheadline).foregroundStyle(DS.muted)
            TextEditor(text: $messageText)
                .frame(minHeight: 110)
                .foregroundStyle(DS.beige)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
            HStack(spacing: 10) {
                Button("لصق وتحليل") {
                    messageText = UIPasteboard.general.string ?? ""
                    analyze()
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(DS.gold)
                Button("تحليل") { analyze() }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.gold)
                Spacer()
                Button("مسح") {
                    messageText = ""; candidates = []; parseFailed = false
                }
                .font(.subheadline).foregroundStyle(DS.muted)
            }
            if parseFailed {
                Label("ما لقينا وقت تحضير واضح، حطه يدوياً تحت",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline).foregroundStyle(DS.amber)
            }
            ForEach(candidates) { c in
                Button {
                    store.data.muster.startMinutes = c.startMinutes
                    if let end = c.endMinutes { store.data.muster.endMinutes = end }
                    Haptics.success()
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: TimeFmt.hm(c.startMinutes) +
                                 (c.endMinutes.map { " – \(TimeFmt.hm($0))" } ?? "") +
                                 " · \(TimeFmt.twelve(c.startMinutes))")
                                .font(.headline).monospacedDigit()
                                .foregroundStyle(DS.beige)
                            Text(c.sentence)
                                .font(.caption).foregroundStyle(DS.muted)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        if c.isMain {
                            Text("وقتك")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Capsule().fill(DS.emerald.opacity(0.2)))
                                .foregroundStyle(DS.emerald)
                        } else {
                            Text("تأكد قبل تختاره")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Capsule().fill(DS.amber.opacity(0.2)))
                                .foregroundStyle(DS.amber)
                        }
                        if store.data.muster.startMinutes == c.startMinutes {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(DS.gold)
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func analyze() {
        candidates = MusterParser.parse(messageText)
        parseFailed = candidates.isEmpty && !messageText.isEmpty
        // Auto-apply only an unambiguous main candidate.
        let mains = candidates.filter { $0.isMain }
        if mains.count == 1, let only = mains.first {
            store.data.muster.startMinutes = only.startMinutes
            if let end = only.endMinutes { store.data.muster.endMinutes = end }
            Haptics.success()
        }
    }

    // MARK: manual time

    private var manualCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "وقت التحضير يدوياً")
            HStack(spacing: 12) {
                TextField("2000", text: $manualText)
                    .keyboardType(.numberPad)
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(DS.beige)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                    .onChange(of: manualText) { _, new in applyManual(new) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("السبت").font(.caption).foregroundStyle(DS.muted)
                    Text(TimeFmt.twelve(s.startMinutes))
                        .font(.title3.weight(.bold)).foregroundStyle(DS.gold)
                }
            }
            HStack(spacing: 8) {
                ForEach([1600, 1800, 2000, 2200], id: \.self) { t in
                    Chip(title: "\(t)", selected: s.startMinutes == (t / 100) * 60 + (t % 100)) {
                        store.data.muster.startMinutes = (t / 100) * 60 + (t % 100)
                        store.data.muster.endMinutes = store.data.muster.startMinutes + 30
                        manualText = "\(t)"
                    }
                }
            }
        }
        .card()
        .onAppear { manualText = TimeFmt.hm(s.startMinutes) }
    }

    private func applyManual(_ text: String) {
        let digits = ArabicText.normalizeDigits(text).filter { $0.isNumber }
        guard digits.count >= 3, let v = Int(digits) else { return }
        let h = digits.count == 3 ? v / 100 : v / 100
        let m = v % 100
        guard h < 24, m < 60 else { return }
        store.data.muster.startMinutes = h * 60 + m
        store.data.muster.endMinutes = h * 60 + m + 30
    }

    // MARK: road

    private var roadCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "الطريق والانطلاق")
            stepperRow(title: "مدة السفر", value: s.travelMinutes, step: 10) {
                store.data.muster.travelMinutes = max(0, $0)
            }
            stepperRow(title: "احتياط الطريق", value: s.bufferMinutes, step: 15) {
                store.data.muster.bufferMinutes = max(0, $0)
            }
            Button("استعادة الافتراضي (ساعتين و20 + احتياط 30)") {
                store.data.muster.travelMinutes = 140
                store.data.muster.bufferMinutes = 30
            }
            .font(.subheadline).foregroundStyle(DS.gold)
            HStack(spacing: 12) {
                StatBlock(label: "الانطلاق المثالي",
                          value: TimeFmt.twelve(departureMinutes), color: DS.gold)
                StatBlock(label: "آخر انطلاق بدون توقف",
                          value: TimeFmt.twelve(latestMinutes), color: DS.orange)
            }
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
                    .foregroundStyle(DS.surface2)
                    .background(Circle().fill(DS.beige.opacity(0.15)))
            }
            Text("\(value) د").monospacedDigit().foregroundStyle(DS.beige)
                .frame(width: 64)
            Button { set(value + step); Haptics.tap() } label: {
                Image(systemName: "plus.circle.fill").font(.title2)
                    .foregroundStyle(DS.gold)
            }
        }
    }

    // MARK: preparation tasks + wake

    private var prepCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "تجهيزك قبل الانطلاق")
            Text("اختر مهامك بنفسك، ما تتفعل من الرسالة.")
                .font(.caption).foregroundStyle(DS.muted)
            FlowChips(tasks: s.prepTasks) { task in
                if let i = store.data.muster.prepTasks.firstIndex(where: { $0.id == task.id }) {
                    store.data.muster.prepTasks[i].enabled.toggle()
                }
            }
            HStack(spacing: 10) {
                TextField("مهمة جديدة", text: $newTaskTitle)
                    .foregroundStyle(DS.beige).padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(DS.surface2))
                Stepper("\(Int(newTaskMinutes)) د", value: $newTaskMinutes,
                        in: 5...180, step: 5)
                    .foregroundStyle(DS.beige)
                    .fixedSize()
                Button("أضف") {
                    let clean = newTaskTitle.trimmingCharacters(in: .whitespaces)
                    guard !clean.isEmpty else { return }
                    store.data.muster.prepTasks.append(
                        PrepTask(title: clean, minutes: Int(newTaskMinutes),
                                 enabled: true, custom: true))
                    newTaskTitle = ""
                }
                .font(.subheadline.weight(.bold)).foregroundStyle(DS.gold)
            }
            ForEach(s.prepTasks.filter { $0.custom }) { task in
                HStack {
                    Text(task.title).foregroundStyle(DS.muted).font(.subheadline)
                    Spacer()
                    Button(role: .destructive) {
                        store.data.muster.prepTasks.removeAll { $0.id == task.id }
                    } label: { Image(systemName: "trash") }
                }
            }
            Divider().overlay(DS.line)
            Picker("الاستيقاظ", selection: Binding(
                get: { s.wakeManual },
                set: { store.data.muster.wakeManual = $0 })) {
                Text("تلقائي").tag(false)
                Text("يدوي").tag(true)
            }
            .pickerStyle(.segmented)
            if s.wakeManual {
                HStack(spacing: 8) {
                    ForEach([10, 11, 12, 13, 14], id: \.self) { h in
                        Chip(title: TimeFmt.twelve(h * 60),
                             selected: s.manualWakeMinutes == h * 60) {
                            store.data.muster.manualWakeMinutes = h * 60
                        }
                    }
                }
                let available = departureMinutes - s.manualWakeMinutes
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
            HStack(spacing: 12) {
                StatBlock(label: "مجموع التجهيز", value: TimeFmt.duration(prepMinutes))
                StatBlock(label: "اصحى الساعة", value: TimeFmt.twelve(wakeMinutes),
                          color: DS.gold)
            }
        }
        .card()
    }

    // MARK: sleep

    private var sleepCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "حاسبة النوم")
            Text("محسوبة على استيقاظك \(TimeFmt.twelve(wakeMinutes)) مع ربع ساعة للغفو.")
                .font(.caption).foregroundStyle(DS.muted)
            HStack(spacing: 12) {
                sleepOption(cycles: 6, title: "نوم مشبع")
                sleepOption(cycles: 5, title: "نوم كافي")
                sleepOption(cycles: 4, title: "الحد الأدنى")
            }
            Divider().overlay(DS.line)
            Text("أبي أصحى الساعة:").font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            HStack(spacing: 8) {
                ForEach([10, 11, 12, 13, 14], id: \.self) { h in
                    Chip(title: TimeFmt.twelve(h * 60),
                         selected: sleepWakeText == "\(h)") {
                        sleepWakeText = "\(h)"
                    }
                }
            }
            if let h = Int(sleepWakeText) {
                let wake = h * 60
                HStack(spacing: 12) {
                    StatBlock(label: "نام (5 دورات)",
                              value: TimeFmt.twelve(wake - 5 * 90 - 15), color: DS.gold)
                    StatBlock(label: "نام (6 دورات)",
                              value: TimeFmt.twelve(wake - 6 * 90 - 15))
                }
            }
        }
        .card()
    }

    private func sleepOption(cycles: Int, title: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(DS.muted)
            Text(TimeFmt.twelve(wakeMinutes - cycles * 90 - 15))
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(DS.beige)
            Text("\(cycles) دورات").font(.caption2).foregroundStyle(DS.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
    }

    // MARK: timeline

    private var timelineCard: some View {
        let steps: [(String, String, Int)] = [
            ("moon.fill", "النوم", wakeMinutes - 5 * 90 - 15),
            ("sunrise.fill", "الاستيقاظ", wakeMinutes),
            ("car.fill", "الانطلاق", departureMinutes),
            ("shield.lefthalf.filled", "التحضير", s.startMinutes)
        ]
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "خط يومك")
            ForEach(Array(steps.enumerated()), id: \.offset) { pair in
                HStack(spacing: 14) {
                    VStack(spacing: 0) {
                        Image(systemName: pair.element.0)
                            .foregroundStyle(DS.gold)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(DS.surface2))
                        if pair.offset < steps.count - 1 {
                            Rectangle().fill(DS.line).frame(width: 2, height: 22)
                        }
                    }
                    Text(pair.element.1).foregroundStyle(DS.beige)
                    Spacer()
                    Text(TimeFmt.twelve(pair.element.2))
                        .font(.headline).monospacedDigit().foregroundStyle(DS.beige)
                }
            }
        }
        .card()
    }

    // MARK: checklist

    private var checklistCard: some View {
        let done = s.checklist.filter { $0.done }.count
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "قائمة التفقد", actionTitle: "تصفير للأسبوع الجاي") {
                for i in store.data.muster.checklist.indices {
                    store.data.muster.checklist[i].done = false
                }
            }
            ProgressView(value: s.checklist.isEmpty ? 0
                         : Double(done) / Double(s.checklist.count))
                .tint(DS.gold)
            ForEach(s.checklist) { item in
                HStack(spacing: 12) {
                    Button {
                        if let i = store.data.muster.checklist.firstIndex(where: { $0.id == item.id }) {
                            store.data.muster.checklist[i].done.toggle()
                            Haptics.tap()
                        }
                    } label: {
                        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(item.done ? DS.emerald : DS.muted)
                    }
                    Text(item.title)
                        .foregroundStyle(item.done ? DS.muted : DS.beige)
                        .strikethrough(item.done)
                    Spacer()
                    if item.custom {
                        Button(role: .destructive) {
                            store.data.muster.checklist.removeAll { $0.id == item.id }
                        } label: { Image(systemName: "trash") }
                    }
                }
            }
            HStack(spacing: 10) {
                TextField("غرض زيادة", text: $newCheckTitle)
                    .foregroundStyle(DS.beige).padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(DS.surface2))
                Button("أضف") {
                    let clean = newCheckTitle.trimmingCharacters(in: .whitespaces)
                    guard !clean.isEmpty else { return }
                    store.data.muster.checklist.append(
                        CheckItem(title: clean, custom: true))
                    newCheckTitle = ""
                }
                .font(.subheadline.weight(.bold)).foregroundStyle(DS.gold)
            }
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
