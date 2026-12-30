import SwiftUI
import UIKit
import WebKit

/// Embedded portal page. Used for pages whose native endpoints are not
/// confirmed yet (exam schedule etc.) and as a login fallback.
struct PortalWebView: UIViewRepresentable {
    let url: URL
    /// Called when navigation reaches a path containing this marker.
    var successMarker: String? = nil
    var onSuccess: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(successMarker: successMarker, onSuccess: onSuccess)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        // Share the one login session: inject cookies saved from the login
        // WebView / native requests before loading, so grades/exam pages
        // do not ask to log in again.
        let cookies = HTTPCookieStorage.shared.cookies ?? []
        let store = config.websiteDataStore.httpCookieStore
        if cookies.isEmpty {
            webView.load(URLRequest(url: url))
        } else {
            let group = DispatchGroup()
            for cookie in cookies {
                group.enter()
                store.setCookie(cookie) { group.leave() }
            }
            group.notify(queue: .main) {
                webView.load(URLRequest(url: url))
            }
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let successMarker: String?
        let onSuccess: (() -> Void)?
        private var fired = false

        init(successMarker: String?, onSuccess: (() -> Void)?) {
            self.successMarker = successMarker
            self.onSuccess = onSuccess
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard let marker = successMarker, !fired,
                  let path = webView.url?.path, path.contains(marker) else { return }
            fired = true
            onSuccess?()
        }
    }
}

/// Performs the real portal login inside an off-screen WKWebView.
/// The school page encrypts the password with its own JavaScript, so posting
/// credentials from URLSession is rejected. Driving the actual form keeps that
/// logic intact while the native fields still let iOS save the password.
final class PortalLoginEngine: NSObject, ObservableObject {
    @Published var captchaImage: UIImage?
    @Published var errorMessage: String?
    @Published var didLogIn = false
    @Published var isLoadingPage = false

    let webView: WKWebView

    private var pageReady = false
    private var pending: Credentials?
    private struct Credentials {
        let account: String
        let password: String
        let captcha: String
    }

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        webView = WKWebView(
            frame: CGRect(x: 0, y: 0, width: 400, height: 800), configuration: config
        )
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    func start() {
        guard !pageReady, !isLoadingPage else { return }
        isLoadingPage = true
        guard let url = URL(string: "/jsxsd/", relativeTo: SessionStore.baseURL) else { return }
        webView.load(URLRequest(url: url))
    }

    /// Reloads just the captcha image (tap on the image).
    func refreshCaptcha() {
        webView.evaluateJavaScript(
            "(function(){var i=document.querySelector("
            + "'img[src*=verifycode],img[src*=VerifyCode],img[id*=SafeCode],img[src*=randcode]'"
            + ");return i?i.src:'';})()"
        ) { [weak self] result, _ in
            let discovered = (result as? String) ?? ""
            Task { @MainActor in
                await self?.loadCaptcha(discovered)
            }
        }
    }

    func submit(account: String, password: String, captcha: String) {
        errorMessage = nil
        let credentials = Credentials(account: account, password: password, captcha: captcha)
        guard pageReady else {
            pending = credentials
            start()
            return
        }
        fill(credentials)
    }

    private func fill(_ credentials: Credentials) {
        let account = Self.jsLiteral(credentials.account)
        let password = Self.jsLiteral(credentials.password)
        let captcha = Self.jsLiteral(credentials.captcha)
        let js = """
        (function(){
          var d=document;
          function q(list){for(var i=0;i<list.length;i++){var e=d.querySelector(list[i]);if(e)return e;}return null;}
          var a=q(['input[name="userAccount"]','#userAccount','input[id*=account]']);
          var p=q(['input[name="userPassword"]','#userPassword','input[type=password]']);
          var c=q(['input[name="RANDOMCODE"]','#RANDOMCODE','input[id*=randcode]','input[id*=code]']);
          if(!a||!p)return 'nofields';
          a.value=\(account);p.value=\(password);
          if(c)c.value=\(captcha);
          var b=q(['#loginButton','input[type=submit]','button[type=submit]','a.btn-login','.login-btn']);
          if(b){b.click();return 'clicked';}
          if(a.form&&a.form.requestSubmit){a.form.requestSubmit();return 'requestSubmit';}
          if(a.form){a.form.submit();return 'formSubmit';}
          return 'nosubmit';
        })()
        """
        webView.evaluateJavaScript(js) { [weak self] result, _ in
            let outcome = (result as? String) ?? ""
            Task { @MainActor in
                guard let self else { return }
                switch outcome {
                case "clicked", "requestSubmit", "formSubmit":
                    break
                case "nofields":
                    self.errorMessage = "教务登录页结构未识别，请改用「网页登录」。"
                case "nosubmit":
                    self.errorMessage = "未能提交登录表单，请改用「网页登录」。"
                default:
                    break
                }
            }
        }
    }

    private func loadCaptcha(_ discovered: String) async {
        await syncCookiesToSharedStorage()
        let resolved: URL?
        if discovered.isEmpty {
            let base = SessionStore.baseURL.appendingPathComponent("jsxsd/verifycode.servlet")
            var components = URLComponents(url: base, resolvingAgainstBaseURL: true)
            components?.queryItems = [
                URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970)))
            ]
            resolved = components?.url
        } else if discovered.hasPrefix("http") {
            resolved = URL(string: discovered)
        } else {
            resolved = URL(string: discovered, relativeTo: SessionStore.baseURL)
        }
        guard let url = resolved else { return }

        var request = URLRequest(url: url)
        request.setValue(JWClient.userAgent, forHTTPHeaderField: "User-Agent")
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (data, _) = try await URLSession(configuration: config).data(for: request)
            if let image = UIImage(data: data) {
                await MainActor.run { self.captchaImage = image }
            }
        } catch {
            // Captcha is optional: the portal also accepts the page's own image.
        }
    }

    private func syncCookiesToSharedStorage() async {
        let cookies: [HTTPCookie] = await withCheckedContinuation { continuation in
            WKWebsiteDataStore.default().httpCookieStore.getAllCookies {
                continuation.resume(returning: $0)
            }
        }
        for cookie in cookies where cookie.domain.contains("gdsty.edu.cn") {
            HTTPCookieStorage.shared.setCookie(cookie)
        }
    }

    private static func jsLiteral(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\\": out += "\\\\"
            case "\"": out += "\\\""
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }
}

extension PortalLoginEngine: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let path = webView.url?.path ?? ""
        if path.contains("xsMain") || path.contains("main.jsp") {
            didLogIn = true
            isLoadingPage = false
            return
        }
        pageReady = true
        isLoadingPage = false
        if let pending {
            self.pending = nil
            fill(pending)
        } else {
            refreshCaptcha()
        }
    }

    func webView(
        _ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error
    ) {
        isLoadingPage = false
        pageReady = false
        errorMessage = "连不上教务系统：\(error.localizedDescription)"
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        isLoadingPage = false
        pageReady = false
        errorMessage = "连不上教务系统：\(error.localizedDescription)"
    }
}

extension PortalLoginEngine: WKUIDelegate {
    /// The portal reports every login failure through alert(), e.g.
    /// 「用户名或密码错误」 or 「验证码错误」. Surface it instead of dropping it.
    func webView(
        _ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void
    ) {
        errorMessage = message
        completionHandler()
    }
}

/// Hosts the engine's web view off-screen so it stays in the view hierarchy
/// (a detached WKWebView loads unreliably).
struct HiddenPortalWebHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @StateObject private var engine = PortalLoginEngine()
    @State private var showWebView = false
    @AppStorage("login.account") private var account = ""
    @State private var password = ""
    @State private var captcha = ""
    @State private var isLoggingIn = false
    @State private var localError: String?

    private var errorMessage: String? { localError ?? engine.errorMessage }

    /// Credentials live in native fields, which is what lets iOS offer to save
    /// them to AutoFill / 钥匙串 after a successful login.
    @MainActor
    private func login() async {
        guard !isLoggingIn else { return }
        let accountText = account.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !accountText.isEmpty, !password.isEmpty else {
            localError = "请输入学号和密码"
            return
        }
        localError = nil
        isLoggingIn = true
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
        )
        engine.submit(
            account: accountText, password: password,
            captcha: captcha.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                Image(systemName: "calendar")
                    .font(.system(size: 44, weight: .light))
                    .foregroundColor(Theme.accent)
                Text("广生态校园")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .padding(.top, 14)
                Text("广东生态工程职业学院 · 教务系统")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondary)
                    .padding(.top, 6)

                GlassCard {
                    VStack(spacing: 12) {
                        TextField("学号", text: $account)
                            .textContentType(.username)
                            .keyboardType(.asciiCapable)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(Theme.background.opacity(0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        SecureField("密码", text: $password)
                            .textContentType(.password)
                            .padding(12)
                            .background(Theme.background.opacity(0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        HStack(spacing: 10) {
                            TextField("验证码", text: $captcha)
                                .textContentType(.oneTimeCode)
                                .keyboardType(.asciiCapable)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(12)
                                .background(Theme.background.opacity(0.7))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            Button {
                                engine.refreshCaptcha()
                            } label: {
                                Group {
                                    if let image = engine.captchaImage {
                                        Image(uiImage: image).resizable().scaledToFit()
                                    } else {
                                        Image(systemName: "arrow.triangle.2.circlepath")
                                            .font(.system(size: 15))
                                            .foregroundColor(Theme.secondary)
                                    }
                                }
                                .frame(width: 92, height: 42)
                                .background(Theme.background.opacity(0.7))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.system(size: 12))
                                .foregroundColor(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            Task { await login() }
                        } label: {
                            HStack(spacing: 6) {
                                if engine.isLoadingPage || isLoggingIn {
                                    ProgressView().tint(.white)
                                }
                                Text(isLoggingIn ? "登录中…" : "登录")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .disabled(isLoggingIn)

                        Text("登录成功后 iOS 会提示保存密码，下次可直接用键盘自动填充。")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(16)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                Button {
                    showWebView = true
                } label: {
                    Text("网页登录（验证码看不清时）")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Theme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Theme.accent.opacity(0.5), lineWidth: 0.8)
                        )
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)

                Text("学校域名对境外网络不通，请使用国内网络或校园网。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.secondary)
                    .padding(.top, 12)
                Spacer()
            }

            // Keeps the login web view alive but invisible. It is laid out at a
            // normal size and moved off-screen so the page and its scripts run
            // as they do in a real browser.
            HiddenPortalWebHost(webView: engine.webView)
                .frame(width: 320, height: 480)
                .opacity(0.01)
                .offset(y: 1200)
                .allowsHitTesting(false)
        }
        .task {
            engine.start()
        }
        .onChange(of: engine.didLogIn) { _, done in
            guard done else { return }
            session.syncCookiesFromWebView {
                Task { @MainActor in
                    session.markLoggedIn()
                    isLoggingIn = false
                    await store.refresh(session: session)
                }
            }
        }
        .onChange(of: engine.errorMessage) { _, message in
            if message != nil { isLoggingIn = false }
        }
        .sheet(isPresented: $showWebView) {
            NavigationStack {
                PortalWebView(
                    url: SessionStore.baseURL,
                    successMarker: "xsMain",
                    onSuccess: {
                        session.syncCookiesFromWebView {
                            Task { @MainActor in
                                session.markLoggedIn()
                                showWebView = false
                                await store.refresh(session: session)
                            }
                        }
                    }
                )
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("教务登录")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showWebView = false }
                    }
                }
            }
        }
    }
}
