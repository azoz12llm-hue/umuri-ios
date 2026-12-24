import SwiftUI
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
                                    reloadToken += 1
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                        .foregroundStyle(DS.gold)
                                }
                                Button {
                                    fullscreen.toggle()
                                } label: {
                                    Image(systemName: fullscreen
                                          ? "arrow.down.right.and.arrow.up.left"
                                          : "arrow.up.left.and.arrow.down.right")
                                        .foregroundStyle(DS.gold)
                                }
                                Button("الإعدادات") { configured = false }
                                    .font(.subheadline).foregroundStyle(DS.gold)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(DS.surface)
                        }
                        BotWebView(address: store.data.botAddress,
                                   reloadToken: reloadToken,
                                   status: $status)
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
                            .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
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
    }

    private func field(_ label: String, text: Binding<String>,
                       placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundStyle(DS.muted)
            TextField(placeholder, text: text)
                .foregroundStyle(DS.beige).padding(12)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
        }
    }
}

struct BotWebView: UIViewRepresentable {
    let address: String
    let reloadToken: Int
    @Binding var status: String

    func makeCoordinator() -> Coordinator { Coordinator(status: $status) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()   // persistent cookies
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        load(webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.lastReload != reloadToken {
            context.coordinator.lastReload = reloadToken
            load(webView)
        }
    }

    private func load(_ webView: WKWebView) {
        var raw = address.trimmingCharacters(in: .whitespaces)
        if !raw.hasPrefix("http://") && !raw.hasPrefix("https://") {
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
        var lastReload = -1

        init(status: Binding<String>) { _status = status }

        func webView(_ webView: WKWebView,
                     didReceive challenge: URLAuthenticationChallenge,
                     completionHandler: @escaping (URLSession.AuthChallengeDisposition,
                                                   URLCredential?) -> Void) {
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
