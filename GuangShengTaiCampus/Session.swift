import Foundation
import WebKit

/// Owns the login session. Login itself happens in a WKWebView (the portal
/// has a graphic captcha); afterwards cookies are copied to URLSession so
/// native requests can call the portal pages directly.
/// No account or password is ever stored by the app.
@MainActor
final class SessionStore: ObservableObject {
    @Published var isLoggedIn: Bool = false

    static let baseURL = URL(string: "https://jw.gdsty.edu.cn")!
    private let loggedInKey = "jw.loggedIn"
    private let cookieKey = "jw.cookies"

    init() {
        isLoggedIn = UserDefaults.standard.bool(forKey: loggedInKey)
        restoreCookies()
    }

    /// Copy cookies from the web view's data store into URLSession storage,
    /// and persist them so the session survives relaunch.
    func syncCookiesFromWebView(completion: @escaping () -> Void) {
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { [weak self] cookies in
            let jwCookies = cookies.filter { $0.domain.contains("gdsty.edu.cn") }
            for cookie in jwCookies {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
            self?.persistCookies(jwCookies)
            completion()
        }
    }

    func markLoggedIn() {
        isLoggedIn = true
        UserDefaults.standard.set(true, forKey: loggedInKey)
    }

    func markSessionExpired() {
        isLoggedIn = false
        UserDefaults.standard.set(false, forKey: loggedInKey)
    }

    func logout() {
        markSessionExpired()
        UserDefaults.standard.removeObject(forKey: cookieKey)
        if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies where cookie.domain.contains("gdsty.edu.cn") {
                HTTPCookieStorage.shared.deleteCookie(cookie)
            }
        }
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(
            ofTypes: types, modifiedSince: Date(timeIntervalSince1970: 0)
        ) {}
    }

    private func persistCookies(_ cookies: [HTTPCookie]) {
        let props = cookies.compactMap { $0.properties }
        if let data = try? NSKeyedArchiver.archivedData(
            withRootObject: props, requiringSecureCoding: false
        ) {
            UserDefaults.standard.set(data, forKey: cookieKey)
        }
    }

    /// Persist the cookies URLSession received during a native login.
    func persistSessionCookies() {
        let cookies = HTTPCookieStorage.shared.cookies?
            .filter { $0.domain.contains("gdsty.edu.cn") } ?? []
        persistCookies(cookies)
    }

    private func restoreCookies() {
        guard let data = UserDefaults.standard.data(forKey: cookieKey),
              let props = try? NSKeyedUnarchiver.unarchiveTopLevelObjectWithData(data)
                as? [[HTTPCookiePropertyKey: Any]] else { return }
        for prop in props {
            if let cookie = HTTPCookie(properties: prop) {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
        }
    }
}

/// Native requests against the portal pages, reusing the login cookies.
struct JWClient {
    static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15"

    private var session: URLSession {
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.timeoutIntervalForRequest = 20
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }

    /// Native login via the portal's form post. Keeping the credentials in
    /// native fields lets iOS offer to save the password (AutoFill).
    func login(account: String, password: String, captcha: String) async throws -> (Bool, String) {
        // A JSESSIONID cookie must exist before the captcha is generated.
        _ = try? await fetchHTML(path: "/jsxsd/")

        guard let loginPage = URL(string: "/jsxsd/xk/LoginToXk", relativeTo: SessionStore.baseURL),
              var components = URLComponents(url: loginPage, resolvingAgainstBaseURL: true)
        else { throw JWError.parseFailed("登录地址无效") }
        components.queryItems = [
            URLQueryItem(name: "userAccount", value: account),
            URLQueryItem(name: "userPassword", value: password),
            URLQueryItem(name: "RANDOMCODE", value: captcha)
        ]
        guard let url = components.url else { throw JWError.parseFailed("登录地址无效") }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(
            "application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type"
        )
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)
        let data: Data
        do {
            let (d, _) = try await session.data(for: request)
            data = d
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw JWError.network(error.localizedDescription)
        }

        let html = Self.decode(data)
        if html.contains("xsMain") || html.contains("main.jsp") {
            return (true, "")
        }
        if let m = HTMLParser.matches("alert\\(['\"](.*?)['\"]", in: html).first,
           !m[1].isEmpty {
            return (false, m[1])
        }
        return (false, "登录未成功，请检查学号、密码与验证码")
    }

    func fetchHTML(path: String) async throws -> String {
        guard let url = URL(string: path, relativeTo: SessionStore.baseURL) else {
            throw JWError.parseFailed("地址无效")
        }
        var request = URLRequest(url: url)
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
            forHTTPHeaderField: "User-Agent"
        )
        let data: Data
        do {
            let (d, _) = try await session.data(for: request)
            data = d
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw JWError.network(error.localizedDescription)
        }
        let html = Self.decode(data)
        if HTMLParser.isLoginOrErrorPage(html) {
            throw JWError.sessionExpired
        }
        return html
    }

    func fetchTimetable(semester: String) async throws -> TimetableResult {
        var path = "/jsxsd/xskb/xskb_list.do"
        if !semester.isEmpty {
            path += "?xnxq01id=\(semester)&zc="
        }
        let html = try await fetchHTML(path: path)
        let result = HTMLParser.parseTimetable(html)
        if result.courses.isEmpty && result.semesters.isEmpty {
            throw JWError.parseFailed("课表页面结构与预期不符")
        }
        return result
    }

    /// Current teaching week from the personal-centre progress label.
    /// Returns nil when the label cannot be found (caller uses a fallback).
    func fetchCurrentWeek() async -> (current: Int, total: Int)? {
        for path in ["/jsxsd/framework/xsMain.jsp",
                     "/jsxsd/framework/main_index_loadkb.jsp"] {
            if let html = try? await fetchHTML(path: path),
               let week = HTMLParser.parseCurrentWeek(html) {
                return week
            }
        }
        return nil
    }

    /// Student info for the 我的 page. Tries the personal-info pages and the
    /// main frame page; nil when none of them exposes the fields.
    func fetchProfile() async -> StudentProfile? {
        let paths = [
            "/jsxsd/grxx/xsxx",
            "/jsxsd/grxx/xsxx.do",
            "/jsxsd/framework/xsMain.jsp"
        ]
        for path in paths {
            guard let html = try? await fetchHTML(path: path) else { continue }
            if let profile = HTMLParser.parseProfile(html) { return profile }
        }
        return nil
    }

    /// Grades: the confirmed frame page contains the list in an iframe.
    /// Throws parseFailed when the structure is not recognised so the UI
    /// can fall back to the embedded web page.
    func fetchGrades() async throws -> [GradeItem] {
        let frame = try await fetchHTML(path: "/jsxsd/kscj/cjcx_frm")
        var items = HTMLParser.parseGrades(frame)
        if items.isEmpty, let src = HTMLParser.iframeSource(frame) {
            let listPath = src.hasPrefix("http") ? src : Self.normalise(src)
            let list = try await fetchHTML(path: listPath)
            items = HTMLParser.parseGrades(list)
        }
        if items.isEmpty {
            throw JWError.parseFailed("成绩列表结构未确认")
        }
        return items
    }

    private static func normalise(_ src: String) -> String {
        if src.hasPrefix("/") { return src }
        return "/jsxsd/kscj/" + src
    }

    private static func decode(_ data: Data) -> String {
        if let s = String(data: data, encoding: .utf8), s.contains("<") {
            return s
        }
        // Portal pages are usually UTF-8, but fall back to GB18030.
        let gb = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(
                CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
            )
        )
        return String(data: data, encoding: gb) ?? ""
    }
}
