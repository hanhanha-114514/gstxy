import SwiftUI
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
                    VStack(alignment: .leading, spacing: 10) {
                        Label("在学校教务页面内登录一次", systemImage: "lock")
                        Label("课表、成绩直接调用教务接口", systemImage: "arrow.down.circle")
                        Label("账号密码只在教务页面输入，App 不保存", systemImage: "checkmark.shield")
                    }
                    .font(.system(size: 13))
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)

                Button {
                    showWebView = true
                } label: {
                    Text("登录教务系统")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)

                Text("学校域名对境外网络不通，请使用国内网络或校园网。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.secondary)
                    .padding(.top, 14)
                Spacer()
            }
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
