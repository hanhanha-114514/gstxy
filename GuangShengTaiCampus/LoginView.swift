import SwiftUI
import UIKit
import WebKit

/// Embedded portal page. Used for login (captcha) and for pages whose
/// native endpoints are not confirmed yet (exam schedule etc.).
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

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var store: ScheduleStore
    @State private var showWebView = false
    @AppStorage("login.account") private var account = ""
    @State private var password = ""
    @State private var captcha = ""
    @State private var captchaToken = UUID().uuidString
    @State private var isLoggingIn = false
    @State private var errorMessage: String?

    private var captchaURL: URL? {
        guard let base = URL(string: "/jsxsd/verifycode.servlet", relativeTo: SessionStore.baseURL)
        else { return nil }
        var components = URLComponents(url: base, resolvingAgainstBaseURL: true)
        components?.queryItems = [URLQueryItem(name: "t", value: captchaToken)]
        return components?.url
    }

    /// Native login keeps the credentials in native text fields, which is what
    /// lets iOS offer to save the password to AutoFill / 钥匙串.
    @MainActor
    private func login() async {
        guard !isLoggingIn else { return }
        let accountText = account.trimmingCharacters(in: .whitespacesAndNewlines)
        let captchaText = captcha.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !accountText.isEmpty, !password.isEmpty else {
            errorMessage = "请输入学号和密码"
            return
        }
        isLoggingIn = true
        errorMessage = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
        )
        defer { isLoggingIn = false }
        do {
            let outcome = try await JWClient().login(
                account: accountText, password: password, captcha: captchaText
            )
            guard outcome.0 else {
                errorMessage = outcome.1
                captchaToken = UUID().uuidString
                captcha = ""
                return
            }
            session.persistSessionCookies()
            session.markLoggedIn()
            await store.refresh(session: session)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
            captchaToken = UUID().uuidString
        }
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
                                captchaToken = UUID().uuidString
                            } label: {
                                AsyncImage(url: captchaURL) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFit()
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
                                if isLoggingIn { ProgressView().tint(.white) }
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
        }
        .task {
            // Fix the session cookie first, otherwise the captcha image is
            // generated for a different session than the login post.
            _ = try? await JWClient().fetchHTML(path: "/jsxsd/")
            captchaToken = UUID().uuidString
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
