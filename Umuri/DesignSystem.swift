import SwiftUI
import UIKit

/// Identity transferred from the approved «تطبيق أموري» space design:
/// cream background, warm white surfaces, deep green, gold accent,
/// hairline beige borders, 18pt radius. Every token adapts to the
/// device appearance (light/dark) instead of forcing dark only.
private func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { trait in
        UIColor(rgb: trait.userInterfaceStyle == .dark ? dark : light)
    })
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255,
                  green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255,
                  alpha: 1)
    }
}

enum DS {
    // Space palette (light / dark)
    static let bg = dyn(0xF6F1E5, 0x0A1E15)            // cream / deep green-black
    static let surface = dyn(0xFFFDF7, 0x10261B)       // warm white / raised green
    static let surface2 = dyn(0xF1E9D4, 0x183325)      // inset fields & chips
    static let gold = dyn(0xA37E1F, 0xD9B64A)
    static let beige = dyn(0x0C3327, 0xF3ECD9)         // primary text (deep green / cream)
    static let muted = dyn(0x5C6B5E, 0xA9B8AB)         // secondary text
    static let line = dyn(0xE2D8BF, 0x24402F)          // hairline border
    static let emerald = dyn(0x0B7A55, 0x2FBF8F)
    static let amber = dyn(0x9A5B00, 0xF5B544)
    static let orange = dyn(0xC2410C, 0xFB923C)
    static let red = dyn(0xB91C1C, 0xF87171)
    /// Deep-green hero card (single headline number), same in both modes.
    static let hero = dyn(0x0C3327, 0x0F3D2C)
    static let onHero = Color(red: 0.965, green: 0.945, blue: 0.898)       // #F6F1E5
    static let onHeroMuted = Color(red: 0.788, green: 0.863, blue: 0.788)  // soft sage
    static let onHeroGold = Color(red: 0.851, green: 0.714, blue: 0.290)   // #D9B64A
    static let onHeroEmerald = Color(red: 0.561, green: 0.890, blue: 0.733)
    /// Light-gold notice card (Thursday summary, banners).
    static let notice = dyn(0xF7ECD2, 0x2E2A14)
    static let noticeLine = dyn(0xE3CF9A, 0x6B5A26)
    /// Text sitting on a gold fill.
    static let onGold = dyn(0xFFFDF7, 0x0C3327)
    static let shadow = dyn(0xE7DCC0, 0x000000)
    // Legacy names kept so call sites stay untouched; navy is gone.
    static let navy = hero
    static let navySurface = surface

    static let radius: CGFloat = 18
    static let controlRadius: CGFloat = 14

    static func riskColor(_ r: RiskLevel) -> Color {
        switch r {
        case .excellent: return emerald
        case .caution: return amber
        case .danger: return orange
        case .emergency: return red
        }
    }
    /// Risk color readable on the deep-green hero card.
    static func riskColorOnHero(_ r: RiskLevel) -> Color {
        switch r {
        case .excellent: return onHeroEmerald
        case .caution: return onHeroGold
        case .danger: return Color(red: 0.984, green: 0.573, blue: 0.235)
        case .emergency: return Color(red: 0.973, green: 0.443, blue: 0.443)
        }
    }
}

struct Card: ViewModifier {
    var padding: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                    .fill(DS.surface)
                    .overlay(RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                        .stroke(DS.line, lineWidth: 1))
                    .shadow(color: DS.shadow.opacity(0.35), radius: 10, y: 3)
            )
    }
}

/// Deep-green hero card carrying the single headline number.
struct HeroCard: ViewModifier {
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                    .fill(DS.hero)
                    .overlay(RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                        .stroke(DS.onHeroGold.opacity(0.35), lineWidth: 1))
            )
    }
}

/// Light-gold notice card for alerts and the Thursday summary.
struct NoticeCard: ViewModifier {
    var padding: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                    .fill(DS.notice)
                    .overlay(RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                        .stroke(DS.noticeLine, lineWidth: 1))
            )
    }
}

extension View {
    func card(padding: CGFloat = 18) -> some View { modifier(Card(padding: padding)) }
    func heroCard(padding: CGFloat = 20) -> some View { modifier(HeroCard(padding: padding)) }
    func noticeCard(padding: CGFloat = 18) -> some View { modifier(NoticeCard(padding: padding)) }
    func screenBG() -> some View {
        self.background(DS.bg.ignoresSafeArea())
            .toolbarBackground(DS.bg, for: .navigationBar)
    }
}

struct SectionTitle: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(DS.beige)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.gold)
            }
        }
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(DS.gold.opacity(0.8))
            Text(title).font(.headline).foregroundStyle(DS.beige)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(DS.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .card()
    }
}

struct StatBlock: View {
    let label: String
    let value: String
    var color: Color = DS.beige
    /// Shows a small chevron hinting the block opens a detail sheet.
    var tappable: Bool = false
    /// Rendered on the deep-green hero card.
    var onHero: Bool = false
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                Text(label).font(.caption)
                    .foregroundStyle(onHero ? DS.onHeroMuted : DS.muted)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if tappable {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(onHero ? DS.onHeroGold : DS.gold)
                }
            }
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GoldButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(title).font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: DS.controlRadius, style: .continuous).fill(DS.gold))
            .foregroundStyle(DS.onGold)
        }
        .buttonStyle(.plain)
    }
}

struct Chip: View {
    let title: String
    var selected: Bool = false
    let action: () -> Void
    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(selected ? DS.gold : DS.surface))
                .foregroundStyle(selected ? DS.onGold : DS.beige)
                .overlay(Capsule().stroke(selected ? Color.clear : DS.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

/// Safe amount-to-text: Int(Double) traps on NaN/inf/huge values, so
/// only convert inside a range Int64 represents exactly.
enum AmountText {
    static func trim(_ v: Double) -> String {
        guard v.isFinite else { return "0" }
        if v.truncatingRemainder(dividingBy: 1) == 0, abs(v) <= 1e15 {
            return String(Int64(v))
        }
        return String(v)
    }
}

/// Labeled numeric text field bound to a Double (edits as text, commits on submit / focus loss).
struct AmountField: View {
    let label: String
    @Binding var value: Double
    @State private var text: String = ""
    @State private var invalid = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundStyle(DS.muted)
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .focused($focused)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(DS.beige)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface))
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius)
                    .stroke(invalid ? DS.red : DS.line, lineWidth: invalid ? 1.5 : 1))
                .onAppear { text = value == 0 ? "" : trim(value) }
                .onChange(of: text) { _, _ in commit() }
                .onChange(of: value) { _, newValue in
                    if !focused {
                        let shown = newValue == 0 ? "" : trim(newValue)
                        if shown != text { text = shown }
                    }
                }
                .onSubmit { commit() }
            if invalid {
                Text("المبلغ غير مفهوم، ما غيّرنا القيمة. اكتبه مثل 1,250 أو ٥٠")
                    .font(.caption).foregroundStyle(DS.red)
            }
        }
    }
    private func trim(_ v: Double) -> String {
        AmountText.trim(v)
    }
    private func commit() {
        let clean = text.trimmingCharacters(in: .whitespaces)
        if clean.isEmpty {
            invalid = false
            value = 0
            return
        }
        // Arabic digits and thousands separators parse correctly; an
        // unparseable amount is flagged, never silently turned into 0.
        if let parsed = AmountParser.parse(clean) {
            invalid = false
            value = parsed
        } else {
            invalid = true
        }
    }
}

// MARK: - Keyboard dismissal (phase 2)

/// Resigns first responder wherever it is, so numeric pads (no return key) can close.
enum KeyboardDismiss {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }
}

/// Tap-outside-to-dismiss installed once per window. Touches are never
/// cancelled, so buttons and scrolling keep working; taps that land on a
/// text field / text editor / control are ignored so focusing a field or
/// using a picker, toggle or stepper does not close the keyboard.
private final class KeyboardTapOutside: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardTapOutside()
    private override init() { super.init() }

    func install(in window: UIWindow) {
        let name = "umuri.keyboardTapOutside"
        if window.gestureRecognizers?.contains(where: { $0.name == name }) == true { return }
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.name = name
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        window.addGestureRecognizer(tap)
    }

    @objc private func handleTap() { KeyboardDismiss.dismiss() }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if current is UITextField || current is UITextView || current is UIControl {
                return false
            }
            view = current.superview
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

private struct KeyboardTapOutsideInstaller: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            if let window = uiView.window {
                KeyboardTapOutside.shared.install(in: window)
            }
        }
    }
}

/// One «تم» button above the keyboard, swipe-to-dismiss on scroll views,
/// and tap-outside-to-dismiss. Apply once per screen/sheet container,
/// never per field, so the button does not repeat.
struct KeyboardDone: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("تم") { KeyboardDismiss.dismiss() }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(DS.gold)
                }
            }
            .background(KeyboardTapOutsideInstaller())
    }
}

extension View {
    func keyboardDone() -> some View { modifier(KeyboardDone()) }
}
