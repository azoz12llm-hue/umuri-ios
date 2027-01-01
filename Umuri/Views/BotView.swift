import SwiftUI
import UIKit
import WebKit

struct BotView: View {
    @EnvironmentObject var store: Store
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var status = "غير متصل"
    @State private var reloadToken = 0
    @State private var fullscreen = false
    @State private var configured = false
    @State private var loadProgress: Double = 0
    @State private var showConverter = false

    var body: some View {
        NavigationStack {
            Group {
                if configured {
                    VStack(spacing: 0) {
                        if !fullscreen {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(status == "متصل" ? DS.emerald : DS.amber)
                                    .frame(width: 9, height: 9)
                                Text(status).font(.caption).foregroundStyle(DS.muted)
                                Spacer()
                                Button {
                                    showConverter = true
                                } label: {
                                    Image(systemName: "dollarsign.arrow.circlepath")
                                        .foregroundStyle(DS.gold)
                                }
                                .accessibilityLabel("محول الدولار والريال")
                                Button {
                                    reloadToken += 1
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                        .foregroundStyle(DS.gold)
                                }
                                .accessibilityLabel("تحديث الداشبورد")
                                Button {
                                    openInSafari()
                                } label: {
                                    Image(systemName: "safari")
                                        .foregroundStyle(DS.gold)
                                }
                                .accessibilityLabel("فتح في Safari")
                                Button {
                                    fullscreen.toggle()
                                } label: {
                                    Image(systemName: fullscreen
                                          ? "arrow.down.right.and.arrow.up.left"
                                          : "arrow.up.left.and.arrow.down.right")
                                        .foregroundStyle(DS.gold)
                                }
                                .accessibilityLabel(fullscreen
                                    ? "إنهاء ملء الشاشة" : "ملء الشاشة")
                                Button("الإعدادات") { configured = false }
                                    .font(.subheadline).foregroundStyle(DS.gold)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(DS.surface)
                        }
                        if loadProgress > 0 && loadProgress < 1 {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Rectangle().fill(DS.surface2)
                                    Rectangle().fill(DS.gold)
                                        .frame(width: geo.size.width * loadProgress)
                                }
                            }
                            .frame(height: 2.5)
                            .animation(.easeInOut(duration: 0.25),
                                       value: loadProgress)
                        }
                        BotWebView(address: store.data.botAddress,
                                   reloadToken: reloadToken,
                                   status: $status,
                                   progress: $loadProgress)
                    }
                    .toolbar(fullscreen ? .hidden : .visible, for: .tabBar)
                    .overlay(alignment: .topLeading) {
                        if fullscreen {
                            Button {
                                fullscreen = false
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(DS.beige)
                                    .padding(12)
                            }
                        }
                    }
                } else {
                    setupForm
                }
            }
            .screenBG()
            .navigationTitle("البوت")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                address = store.data.botAddress
                username = Keychain.get("username")
                password = Keychain.get("password")
                configured = !address.isEmpty && !username.isEmpty
            }
            .sheet(isPresented: $showConverter) {
                financeSheetWrap(store: store) { CurrencyConverterSheet() }
            }
        }
    }

    private func openInSafari() {
        var raw = store.data.botAddress.trimmingCharacters(in: .whitespaces)
        let lower = raw.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            raw = "http://" + raw
        }
        if let url = URL(string: raw) {
            UIApplication.shared.open(url)
        }
    }

    private var setupForm: some View {
        ScrollView {
            VStack(spacing: 16) {
                EmptyState(icon: "chart.xyaxis.line",
                           title: "اربط داشبورد بوتك",
                           message: "حط عنوان السيرفر وبيانات الدخول مرة وحدة، وبعدها يفتح مباشرة بدون ما يطلبها كل مرة. بياناتك تنحفظ بسلسلة مفاتيح آيفونك بس.")
                VStack(alignment: .leading, spacing: 14) {
                    field("عنوان الداشبورد (IP أو رابط)", text: $address,
                          placeholder: "مثال: 1.2.3.4")
                    field("اسم المستخدم", text: $username, placeholder: "اليوزر")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("كلمة المرور").font(.caption).foregroundStyle(DS.muted)
                        SecureField("الباسورد", text: $password)
                            .foregroundStyle(DS.beige).padding(12)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    }
                    GoldButton(title: "حفظ وفتح الداشبورد", icon: "checkmark") {
                        let clean = address.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty, !username.isEmpty else { return }
                        store.data.botAddress = clean
                        Keychain.set(username, for: "username")
                        Keychain.set(password, for: "password")
                        status = "جاري الاتصال"
                        configured = true
                        reloadToken += 1
                    }
                    if !store.data.botAddress.isEmpty {
                        Button("مسح بيانات الدخول", role: .destructive) {
                            Keychain.clear()
                            username = ""; password = ""
                            store.data.botAddress = ""
                            address = ""
                        }
                    }
                }
                .card()
            }
            .padding(16)
        }
        .keyboardDone()
    }

    private func field(_ label: String, text: Binding<String>,
                       placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundStyle(DS.muted)
            TextField(placeholder, text: text)
                .foregroundStyle(DS.beige).padding(12)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
        }
    }
}

struct BotWebView: UIViewRepresentable {
    let address: String
    let reloadToken: Int
    @Binding var status: String
    @Binding var progress: Double

    func makeCoordinator() -> Coordinator {
        Coordinator(status: $status, progress: $progress, address: address)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()   // persistent cookies
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        let refresh = UIRefreshControl()
        refresh.tintColor = UIColor(red: 0.788, green: 0.635, blue: 0.153,
                                    alpha: 1)
        refresh.addTarget(context.coordinator,
                          action: #selector(Coordinator.pullToRefresh(_:)),
                          for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        context.coordinator.observeProgress(of: webView)
        load(webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.savedHost = Coordinator.host(of: address)
        if context.coordinator.lastReload != reloadToken {
            context.coordinator.lastReload = reloadToken
            load(webView)
        }
    }

    private func load(_ webView: WKWebView) {
        var raw = address.trimmingCharacters(in: .whitespaces)
        let lower = raw.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            raw = "http://" + raw
        }
        guard let url = URL(string: raw) else {
            status = "العنوان غير صحيح"
            return
        }
        status = "جاري الاتصال"
        webView.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        @Binding var status: String
        @Binding var progress: Double
        var lastReload = -1
        var savedHost: String
        private var progressObservation: NSKeyValueObservation?

        init(status: Binding<String>, progress: Binding<Double>,
             address: String) {
            _status = status
            _progress = progress
            savedHost = Coordinator.host(of: address)
        }

        static func host(of address: String) -> String {
            var raw = address.trimmingCharacters(in: .whitespaces)
            let lower = raw.lowercased()
            if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
                raw = "http://" + raw
            }
            return URL(string: raw)?.host?.lowercased() ?? ""
        }

        func observeProgress(of webView: WKWebView) {
            progressObservation = webView.observe(\.estimatedProgress,
                                                  options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async {
                    self?.progress = view.estimatedProgress
                }
            }
        }

        @objc func pullToRefresh(_ sender: UIRefreshControl) {
            var view: UIView? = sender.superview
            while let current = view, !(current is WKWebView) {
                view = current.superview
            }
            (view as? WKWebView)?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                sender.endRefreshing()
            }
        }

        func webView(_ webView: WKWebView,
                     didReceive challenge: URLAuthenticationChallenge,
                     completionHandler: @escaping (URLSession.AuthChallengeDisposition,
                                                   URLCredential?) -> Void) {
            if challenge.previousFailureCount > 0 {
                DispatchQueue.main.async {
                    self.status = "خطأ في اسم المستخدم أو كلمة المرور"
                }
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            // Never send the password anywhere but the saved host.
            guard !savedHost.isEmpty,
                  challenge.protectionSpace.host.lowercased() == savedHost
            else {
                DispatchQueue.main.async {
                    self.status = "طلب دخول من مضيف غير المحفوظ، رفضناه"
                }
                completionHandler(.cancelAuthenticationChallenge, nil)
                return
            }
            let user = Keychain.get("username")
            let pass = Keychain.get("password")
            if challenge.protectionSpace.authenticationMethod
                == NSURLAuthenticationMethodHTTPBasic, !user.isEmpty {
                let credential = URLCredential(user: user, password: pass,
                                               persistence: .forSession)
                completionHandler(.useCredential, credential)
            } else {
                completionHandler(.performDefaultHandling, nil)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            status = "متصل"
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!,
                     withError error: Error) {
            status = "تعذر الاتصال"
        }

        func webView(_ webView: WKWebView,
                     didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            status = "تعذر الاتصال"
        }
    }
}
