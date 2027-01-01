import SwiftUI
import UIKit
import WebKit

/// Modern Heritage × Tactical Precision Design System:
/// Warm alabaster cream, deep heritage emerald, burnished gold, hairline borders,
/// precision tick-mark gauges, and adaptive light/dark tokens.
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
    // Core palette (light / dark)
    static let bg = dyn(0xF6F1E5, 0x071610)            // alabaster cream / deep forest-black
    static let surface = dyn(0xFFFDF7, 0x0E2219)       // luminous ivory / raised slate-emerald
    static let surface2 = dyn(0xEFE7D3, 0x152E22)      // matte sand / recessed moss
    static let gold = dyn(0xA37E1F, 0xE0BC54)
    static let beige = dyn(0x0B3024, 0xF3ECD9)         // primary text
    static let muted = dyn(0x5A6A5C, 0xA4B5A7)         // secondary text
    static let line = dyn(0xDFD4B8, 0x213D2E)          // tactical hairline
    static let emerald = dyn(0x0B7A55, 0x2FBF8F)
    static let amber = dyn(0x9A5B00, 0xF5B544)
    static let orange = dyn(0xC2410C, 0xFB923C)
    static let red = dyn(0xB91C1C, 0xF87171)

    /// Deep-green hero card tokens.
    static let hero = dyn(0x0B3024, 0x0D3829)
    static let heroDeep = dyn(0x072118, 0x071D15)
    static let onHero = Color(red: 0.965, green: 0.945, blue: 0.898)
    static let onHeroMuted = Color(red: 0.788, green: 0.863, blue: 0.788)
    static let onHeroGold = Color(red: 0.878, green: 0.737, blue: 0.329)
    static let onHeroEmerald = Color(red: 0.561, green: 0.890, blue: 0.733)

    /// Light-gold notice card.
    static let notice = dyn(0xF7ECD2, 0x2B2512)
    static let noticeLine = dyn(0xE0CA91, 0x6B5A26)
    static let onGold = dyn(0xFFFDF7, 0x0A241A)
    static let shadow = dyn(0xDDD0B0, 0x000000)

    // Legacy aliases
    static let navy = hero
    static let navySurface = surface

    static let radius: CGFloat = 18
    static let controlRadius: CGFloat = 14

    static var heroGradient: LinearGradient {
        LinearGradient(colors: [hero, heroDeep],
                       startPoint: .topLeading,
                       endPoint: .bottomTrailing)
    }

    static var goldGradient: LinearGradient {
        LinearGradient(colors: [gold, gold.opacity(0.86)],
                       startPoint: .topLeading,
                       endPoint: .bottomTrailing)
    }

    static let chartPalette: [Color] = [
        gold,
        emerald,
        amber,
        orange,
        Color(red: 0.18, green: 0.55, blue: 0.55),
        red,
        Color(red: 0.55, green: 0.42, blue: 0.25),
        Color(red: 0.36, green: 0.48, blue: 0.42)
    ]

    static func riskColor(_ r: RiskLevel) -> Color {
        switch r {
        case .excellent: return emerald
        case .caution: return amber
        case .danger: return orange
        case .emergency: return red
        }
    }

    static func riskColorOnHero(_ r: RiskLevel) -> Color {
        switch r {
        case .excellent: return onHeroEmerald
        case .caution: return onHeroGold
        case .danger: return Color(red: 0.984, green: 0.573, blue: 0.235)
        case .emergency: return Color(red: 0.973, green: 0.443, blue: 0.443)
        }
    }
}

// MARK: - Card Modifiers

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
                        .stroke(DS.line, lineWidth: 0.75))
                    .shadow(color: DS.shadow.opacity(0.28), radius: 10, y: 3)
            )
    }
}

struct BentoCard: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                    .fill(DS.surface)
                    .overlay(RoundedRectangle(cornerRadius: DS.radius, style: .continuous)
                        .stroke(DS.line, lineWidth: 0.75))
                    .shadow(color: DS.shadow.opacity(0.22), radius: 8, y: 2)
            )
    }
}

struct HeroCard: ViewModifier {
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: DS.radius + 2, style: .continuous)
                        .fill(DS.heroGradient)
                    RadialGradient(
                        colors: [DS.onHeroGold.opacity(0.16), .clear],
                        center: .topTrailing,
                        startRadius: 4,
                        endRadius: 210)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radius + 2, style: .continuous))
                }
                .overlay(RoundedRectangle(cornerRadius: DS.radius + 2, style: .continuous)
                    .stroke(DS.onHeroGold.opacity(0.38), lineWidth: 0.85))
                .shadow(color: DS.heroDeep.opacity(0.24), radius: 14, y: 6)
            )
    }
}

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
                        .stroke(DS.noticeLine, lineWidth: 0.85))
            )
    }
}

extension View {
    func card(padding: CGFloat = 18) -> some View { modifier(Card(padding: padding)) }
    func bentoCard(padding: CGFloat = 14) -> some View { modifier(BentoCard(padding: padding)) }
    func heroCard(padding: CGFloat = 20) -> some View { modifier(HeroCard(padding: padding)) }
    func noticeCard(padding: CGFloat = 18) -> some View { modifier(NoticeCard(padding: padding)) }
    func screenBG() -> some View {
        self.background(DS.bg.ignoresSafeArea())
            .toolbarBackground(DS.bg, for: .navigationBar)
    }
}

// MARK: - Bespoke Tactical Components

struct TacticalSegmentedControl<T: Hashable>: View {
    struct Option: Identifiable {
        let id: T
        let title: String
    }

    @Binding var selection: T
    let options: [Option]
    @Namespace private var pillNamespace

    init(selection: Binding<T>, options: [(T, String)]) {
        self._selection = selection
        self.options = options.map { Option(id: $0.0, title: $0.1) }
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let active = selection == option.id
                Button {
                    guard !active else { return }
                    Haptics.tap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        selection = option.id
                    }
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(active ? .bold : .semibold))
                        .foregroundStyle(active ? DS.onGold : DS.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if active {
                                Capsule()
                                    .fill(DS.goldGradient)
                                    .matchedGeometryEffect(id: "tacticalPill",
                                                           in: pillNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(DS.surface2)
                .overlay(Capsule().stroke(DS.line, lineWidth: 0.75))
        )
    }
}

/// Circular precision bezel with 24 tactical tick marks and smooth progress arc.
struct PrecisionGaugeRing<Center: View>: View {
    let progress: Double
    var tint: Color = DS.onHeroGold
    var trackColor: Color = DS.onHero.opacity(0.14)
    var size: CGFloat = 78
    var lineWidth: CGFloat = 6
    @ViewBuilder var center: () -> Center

    private var clamped: Double {
        guard progress.isFinite else { return 0 }
        return min(max(progress, 0), 1)
    }

    var body: some View {
        ZStack {
            Canvas { ctx, canvasSize in
                let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let outerR = min(canvasSize.width, canvasSize.height) / 2 - 1
                let ticks = 24
                for i in 0..<ticks {
                    let angle = Angle.degrees(Double(i) / Double(ticks) * 360 - 90).radians
                    let isMajor = i % 6 == 0
                    let innerR = outerR - (isMajor ? 4.5 : 2.5)
                    var path = Path()
                    path.move(to: CGPoint(x: c.x + cos(angle) * innerR,
                                          y: c.y + sin(angle) * innerR))
                    path.addLine(to: CGPoint(x: c.x + cos(angle) * outerR,
                                             y: c.y + sin(angle) * outerR))
                    ctx.stroke(path,
                               with: .color(trackColor.opacity(isMajor ? 1.8 : 0.9)),
                               lineWidth: isMajor ? 1.2 : 0.75)
                }
            }
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)
                .padding(7)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(7)
                .animation(.spring(response: 0.45, dampingFraction: 0.85), value: clamped)
            center()
        }
        .frame(width: size, height: size)
    }
}

struct TacticalProgressBar: View {
    let value: Double
    var tint: Color = DS.gold
    var threshold: Double? = nil
    var height: CGFloat = 8

    private var clamped: Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(DS.surface2)
                    .overlay(Capsule().stroke(DS.line.opacity(0.7), lineWidth: 0.5))
                Capsule()
                    .fill(LinearGradient(colors: [tint, tint.opacity(0.82)],
                                         startPoint: .leading,
                                         endPoint: .trailing))
                    .frame(width: max(geo.size.width * clamped, clamped > 0 ? height : 0))
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: clamped)
                if let threshold, threshold > 0, threshold < 1 {
                    Rectangle()
                        .fill(DS.beige.opacity(0.45))
                        .frame(width: 1.5, height: height + 3)
                        .offset(x: geo.size.width * threshold)
                }
            }
        }
        .frame(height: height)
    }
}

struct BentoTile: View {
    let icon: String
    let label: String
    let value: String
    var subtitle: String? = nil
    var accent: Color = DS.gold
    var valueColor: Color = DS.beige
    var tappable: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(accent)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(accent.opacity(0.14)))
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DS.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                if tappable {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(DS.gold)
                }
            }
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(DS.muted)
                    .lineLimit(1)
            }
        }
        .bentoCard(padding: 13)
        .contentShape(Rectangle())
    }
}

struct SegmentedEnvelopeBar: View {
    let safe: Double
    let reserved: Double
    let surplus: Double
    let total: Double

    private var denom: Double { max(total, 1) }
    private var safeFrac: Double { min(max(safe / denom, 0), 1) }
    private var resFrac: Double { min(max(reserved / denom, 0), 1 - safeFrac) }
    private var surFrac: Double { max(1 - safeFrac - resFrac, 0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 6).fill(DS.emerald)
                        .frame(width: geo.size.width * safeFrac)
                    RoundedRectangle(cornerRadius: 6).fill(DS.amber)
                        .frame(width: geo.size.width * resFrac)
                    RoundedRectangle(cornerRadius: 6).fill(DS.gold)
                        .frame(width: geo.size.width * surFrac)
                }
            }
            .frame(height: 12)
            HStack(spacing: 14) {
                legendDot("متاح", DS.emerald)
                legendDot("محجوز", DS.amber)
                legendDot("فائض", DS.gold)
            }
        }
    }

    private func legendDot(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption2).foregroundStyle(DS.muted)
        }
    }
}

// MARK: - Shared UI Primitives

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
                .foregroundStyle(DS.gold.opacity(0.85))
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
    var tappable: Bool = false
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
            .background(
                RoundedRectangle(cornerRadius: DS.controlRadius, style: .continuous)
                    .fill(DS.goldGradient)
                    .shadow(color: DS.gold.opacity(0.22), radius: 6, y: 2)
            )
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
                .overlay(Capsule().stroke(selected ? Color.clear : DS.line, lineWidth: 0.85))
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
    var allowNegative: Bool = false
    var maxValue: Double? = nil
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
                    .stroke(invalid ? DS.red : DS.line, lineWidth: invalid ? 1.5 : 0.85))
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
        if let parsed = AmountParser.parse(clean) {
            if !allowNegative && parsed < 0 {
                invalid = true
                return
            }
            invalid = false
            if let maxValue {
                let capped = SliderRange.clamp(parsed, max: maxValue)
                value = capped
                if capped != parsed {
                    text = trim(capped)
                }
            } else {
                value = parsed
            }
        } else {
            invalid = true
        }
    }
}

// MARK: - Keyboard dismissal

enum KeyboardDismiss {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }
}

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
            if current is UITextField || current is UITextView
                || current is UIControl || current is WKWebView {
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
