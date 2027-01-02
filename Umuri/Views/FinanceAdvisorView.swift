import SwiftUI
import UIKit

struct FinanceAdvisorView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @StateObject private var vm = FinanceAdvisorVM()
    @State private var input = ""
    @State private var apiKeyInput = ""
    @State private var hasApiKey = !Keychain.get("geminiApiKey").isEmpty
    @State private var connecting = false

    private let quickPrompts = [
        "شالوضع هالويكند؟",
        "وش أعزل بالفرعي الحين؟",
        "يمدي أشتري شي بـ 200؟",
        "كيف أقفل ديوني أسرع؟"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                liveStatusBar
                if !hasApiKey {
                    onboardingCard
                } else {
                    chatArea
                    quickPromptsBar
                    inputBar
                }
            }
            .screenBG()
            .navigationTitle("المستشار المالي")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !vm.messages.isEmpty {
                        Button("مسح") {
                            Haptics.tap()
                            vm.clearChat()
                        }
                        .font(.subheadline)
                        .foregroundStyle(DS.gold)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DS.muted)
                    }
                    .accessibilityLabel("إغلاق")
                }
            }
            .onAppear {
                hasApiKey = !Keychain.get("geminiApiKey").isEmpty
                vm.reloadMessages()
            }
        }
    }

    private var liveStatusBar: some View {
        let data = store.data
        let modelLabel = data.selectedGeminiModel.isEmpty ? "تلقائي (Neon/Helium)" : data.selectedGeminiModel
        return VStack(spacing: 6) {
            HStack(spacing: 10) {
                statusPill("الرصيد", Money.fmt(data.balance, hide: data.hideAmounts), DS.beige)
                statusPill("بطاقة الصرف", Money.fmt(data.spendingCardAmount, hide: data.hideAmounts), DS.emerald)
                statusPill("الفائض", Money.fmt(data.surplusCarried, hide: data.hideAmounts), DS.gold)
            }
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.caption2)
                    .foregroundStyle(DS.gold)
                Text("الموديل: \(modelLabel)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DS.muted)
                    .lineLimit(1)
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(DS.surface)
        .overlay(alignment: .bottom) {
            Divider().overlay(DS.line)
        }
    }

    private func statusPill(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundStyle(DS.muted)
            Text(value)
                .font(.caption.weight(.bold)).monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(DS.surface2))
    }

    private var onboardingCard: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.title2)
                            .foregroundStyle(DS.onHeroGold)
                        Text("مستشارك المالي الذكي")
                            .font(.headline)
                            .foregroundStyle(DS.onHero)
                    }
                    Text("يقرأ وضعك المالي لحظياً (المظاريف، التحضير، الديون، والفواتير) وينفّذ لك تسجيل المصاريف والتسويات وسداد الديون مباشرة مع زر تراجع.")
                        .font(.subheadline)
                        .foregroundStyle(DS.onHeroMuted)
                }
                .heroCard()

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "ربط مفتاح Gemini API")
                    Text("أنشئ مفتاحاً مجانياً من Google AI Studio والصقه هنا. يُحفظ المفتاح في سلسلة مفاتيح جهازك (Keychain) فقط ولا يُصدّر مع النسخ الاحتياطية.")
                        .font(.caption)
                        .foregroundStyle(DS.muted)
                    SecureField("AIza...", text: $apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(DS.beige)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                    if let err = vm.errorMessage {
                        Text(err).font(.caption).foregroundStyle(DS.red)
                    }
                    GoldButton(title: connecting ? "جاري الاتصال وجلب الموديلات..." : "حفظ وجلب الموديلات",
                               icon: "checkmark.shield.fill") {
                        connectAndFetch()
                    }
                    .disabled(connecting)
                }
                .card()
            }
            .padding(16)
        }
        .keyboardDone()
    }

    private func connectAndFetch() {
        let clean = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            vm.errorMessage = "الصق مفتاح Gemini API أولاً."
            return
        }
        connecting = true
        vm.errorMessage = nil
        Task {
            defer { connecting = false }
            do {
                let models = try await GeminiAdvisor.fetchAvailableModels(apiKey: clean)
                Keychain.set(clean, for: "geminiApiKey")
                vm.availableModels = models
                if store.data.selectedGeminiModel.isEmpty, let best = models.first?.id {
                    store.data.selectedGeminiModel = best
                }
                hasApiKey = true
                Haptics.success()
            } catch {
                vm.errorMessage = error.localizedDescription
            }
        }
    }

    private var chatArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    if vm.messages.isEmpty {
                        EmptyState(
                            icon: "sparkles",
                            title: "أهلاً بك، جاهز نرتب أمورك",
                            message: "اسألني عن وضعك هالويكند، تقسيمة بطاقة الصرف، أو قل لي وش صرفت وبسجّله لك مباشرة.")
                    }
                    ForEach(vm.messages) { msg in
                        messageBubble(msg)
                            .id(msg.id)
                    }
                    if vm.isLoading {
                        HStack(spacing: 8) {
                            ProgressView().tint(DS.gold)
                            Text(vm.statusText)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(DS.muted)
                            Spacer()
                        }
                        .padding(12)
                        .card(padding: 10)
                        .id("loadingIndicator")
                    }
                    if let err = vm.errorMessage {
                        Label(err, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DS.red)
                            .noticeCard(padding: 12)
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: vm.messages.count) { _, _ in
                if let last = vm.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .onChange(of: vm.isLoading) { _, loading in
                if loading {
                    withAnimation { proxy.scrollTo("loadingIndicator", anchor: .bottom) }
                }
            }
        }
    }

    @ViewBuilder
    private func messageBubble(_ msg: AdvisorMessage) -> some View {
        let isUser = msg.role == "user"
        HStack {
            if isUser {
                Text(msg.text)
                    .font(.subheadline)
                    .foregroundStyle(DS.onGold)
                    .padding(13)
                    .background(
                        RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                            .fill(DS.goldGradient)
                    )
                    .frame(maxWidth: 300, alignment: .leading)
                Spacer(minLength: 40)
            } else {
                Spacer(minLength: 24)
                VStack(alignment: .leading, spacing: 10) {
                    Text(LocalizedStringKey(msg.text))
                        .font(.subheadline)
                        .foregroundStyle(DS.beige)
                        .textSelection(.enabled)

                    ForEach(msg.actions) { action in
                        ExecutedActionBadge(action: action) {
                            vm.undoAction(messageId: msg.id, actionId: action.id, store: store)
                        }
                    }
                }
                .card(padding: 14)
            }
        }
    }

    private var quickPromptsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(quickPrompts, id: \.self) { prompt in
                    Button {
                        Haptics.tap()
                        sendText(prompt)
                    } label: {
                        Text(prompt)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(DS.surface2))
                            .overlay(Capsule().stroke(DS.line, lineWidth: 0.75))
                            .foregroundStyle(DS.beige)
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.isLoading)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .background(DS.bg)
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            Button {
                if let clip = UIPasteboard.general.string, !clip.isEmpty {
                    input = clip
                    Haptics.tap()
                }
            } label: {
                Image(systemName: "doc.on.clipboard")
                    .font(.body)
                    .foregroundStyle(DS.gold)
                    .padding(10)
                    .background(Circle().fill(DS.surface2))
            }
            .accessibilityLabel("لصق من الحافظة")

            TextField("اسأل المستشار أو قل له وش صرفت...", text: $input, axis: .vertical)
                .lineLimit(1...4)
                .foregroundStyle(DS.beige)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))

            Button {
                let text = input
                input = ""
                sendText(text)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.isLoading ? DS.muted : DS.gold)
            }
            .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.isLoading)
            .accessibilityLabel("إرسال")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(DS.surface)
        .overlay(alignment: .top) {
            Divider().overlay(DS.line)
        }
    }

    private func sendText(_ text: String) {
        KeyboardDismiss.dismiss()
        Task {
            await vm.send(userText: text, store: store)
        }
    }
}

private struct ExecutedActionBadge: View {
    let action: ExecutedAction
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: action.undone ? "arrow.uturn.backward.circle.fill" : "checkmark.seal.fill")
                .font(.caption)
                .foregroundStyle(action.undone ? DS.muted : DS.emerald)
            Text(action.summary)
                .font(.caption.weight(.semibold))
                .foregroundStyle(action.undone ? DS.muted : DS.beige)
                .strikethrough(action.undone)
            Spacer()
            if action.undone {
                Text("تم التراجع")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DS.muted)
            } else if action.txnId != nil {
                Button("تراجع", action: onUndo)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(DS.gold.opacity(0.18)))
                    .foregroundStyle(DS.gold)
            }
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 11).fill(DS.surface2))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(DS.line, lineWidth: 0.7))
    }
}
