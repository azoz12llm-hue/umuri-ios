import SwiftUI
import UIKit

/// Identity taken from the app icon: deep green, beige, gold.
enum DS {
    static let bg = Color(red: 0.043, green: 0.082, blue: 0.071)          // #0B1512
    static let surface = Color(red: 0.078, green: 0.129, blue: 0.110)     // #14211C
    static let surface2 = Color(red: 0.106, green: 0.169, blue: 0.141)    // #1B2B24
    static let gold = Color(red: 0.788, green: 0.635, blue: 0.153)        // #C9A227
    static let beige = Color(red: 0.910, green: 0.863, blue: 0.765)       // #E8DCC3
    static let emerald = Color(red: 0.063, green: 0.725, blue: 0.506)     // #10B981
    static let amber = Color(red: 0.961, green: 0.620, blue: 0.043)
    static let orange = Color(red: 0.976, green: 0.451, blue: 0.086)
    static let red = Color(red: 0.937, green: 0.267, blue: 0.267)
    static let navy = Color(red: 0.055, green: 0.106, blue: 0.180)        // finance identity
    static let navySurface = Color(red: 0.078, green: 0.145, blue: 0.243)
    static let muted = Color(red: 0.62, green: 0.68, blue: 0.64)
    static let line = Color.white.opacity(0.07)

    static func riskColor(_ r: RiskLevel) -> Color {
        switch r {
        case .excellent: return emerald
        case .caution: return amber
        case .danger: return orange
        case .emergency: return red
        }
    }
}

struct Card: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(DS.surface)
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(DS.line, lineWidth: 1))
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(Card(padding: padding)) }
    func screenBG() -> some View {
        self.background(DS.bg.ignoresSafeArea())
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
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                Text(label).font(.caption).foregroundStyle(DS.muted)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if tappable {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(DS.gold.opacity(0.85))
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
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(DS.gold))
            .foregroundStyle(Color(red: 0.09, green: 0.11, blue: 0.07))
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
                .background(Capsule().fill(selected ? DS.gold : DS.surface2))
                .foregroundStyle(selected ? Color.black.opacity(0.85) : DS.beige)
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
                .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(invalid ? DS.red : Color.clear, lineWidth: 1.5))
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
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(v)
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
