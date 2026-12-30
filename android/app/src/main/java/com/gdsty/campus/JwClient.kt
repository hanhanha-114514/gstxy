package com.gdsty.campus

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/** 教务系统的会话 Cookie，持久化在本地，重启 App 不用重新登录。 */
object CookieJar {
    private val cookies = linkedMapOf<String, String>()

    fun load() {
        cookies.clear()
        mergeHeader(Prefs.string("cookies"))
    }

    fun header(): String = cookies.entries.joinToString("; ") { "${it.key}=${it.value}" }

    fun isEmpty(): Boolean = cookies.isEmpty()

    fun mergeHeader(raw: String?) {
        if (raw.isNullOrEmpty()) return
        raw.split(";").forEach { part ->
            val text = part.trim()
            val eq = text.indexOf('=')
            if (eq > 0) {
                val name = text.substring(0, eq).trim()
                val value = text.substring(eq + 1).trim()
                if (name.isNotEmpty()) cookies[name] = value
            }
        }
    }

    fun mergeSetCookies(headers: List<String>) {
        headers.forEach { raw ->
            val first = raw.substringBefore(';').trim()
            val eq = first.indexOf('=')
            if (eq > 0) cookies[first.substring(0, eq).trim()] = first.substring(eq + 1).trim()
        }
    }

    fun save() = Prefs.put("cookies", header())

    fun clear() {
        cookies.clear()
        Prefs.remove("cookies")
    }
}

/** 把本地 Cookie 同步到 WebView，网页兜底页才不会重新要求登录。 */
object WebCookies {
    fun pushToWebView(url: String) {
        val manager = android.webkit.CookieManager.getInstance()
        manager.setAcceptCookie(true)
        CookieJar.header().split("; ").forEach { pair ->
            val eq = pair.indexOf('=')
            if (eq > 0) {
                val name = pair.substring(0, eq)
                val value = pair.substring(eq + 1)
                manager.setCookie(url, "$name=$value; path=/")
            }
        }
        manager.flush()
    }

    fun pullFromWebView(url: String) {
        CookieJar.mergeHeader(android.webkit.CookieManager.getInstance().getCookie(url))
        CookieJar.save()
    }
}

/** 复用登录 Cookie 访问教务系统页面。 */
object JwClient {
    const val BASE = "https://jw.gdsty.edu.cn"
    const val UA =
        "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 " +
            "(KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36"

    private fun open(path: String): HttpURLConnection {
        val url = if (path.startsWith("http")) path else BASE + path
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 15000
        conn.readTimeout = 20000
        conn.instanceFollowRedirects = true
        conn.useCaches = false
        conn.setRequestProperty("User-Agent", UA)
        conn.setRequestProperty(
            "Accept",
            "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"
        )
        conn.setRequestProperty("Accept-Language", "zh-CN,zh;q=0.9")
        val cookie = CookieJar.header()
        if (cookie.isNotEmpty()) conn.setRequestProperty("Cookie", cookie)
        return conn
    }

    private fun captureCookies(conn: HttpURLConnection) {
        val headers = conn.headerFields ?: return
        val setCookies = headers.entries
            .filter { it.key != null && it.key.equals("Set-Cookie", ignoreCase = true) }
            .flatMap { it.value ?: emptyList() }
        if (setCookies.isNotEmpty()) {
            CookieJar.mergeSetCookies(setCookies)
            CookieJar.save()
        }
    }

    private fun decode(data: ByteArray): String {
        val utf8 = String(data, Charsets.UTF_8)
        if (utf8.contains("<")) return utf8
        return try {
            String(data, charset("GB18030"))
        } catch (e: Exception) {
            ""
        }
    }

    private suspend fun fetchBytes(path: String): ByteArray = withContext(Dispatchers.IO) {
        val conn = try {
            open(path)
        } catch (e: Exception) {
            throw JwException(
                JwException.Kind.NETWORK,
                "连不上学校教务系统（${e.message}）。学校域名对境外网络不通，请切换到国内网络或校园网后重试。"
            )
        }
        try {
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val bytes = stream?.use { input ->
                val buffer = ByteArrayOutputStream()
                input.copyTo(buffer)
                buffer.toByteArray()
            } ?: ByteArray(0)
            captureCookies(conn)
            if (code !in 200..299) {
                throw JwException(
                    JwException.Kind.NETWORK,
                    "教务系统返回 HTTP $code，请稍后重试。"
                )
            }
            bytes
        } catch (e: JwException) {
            throw e
        } catch (e: Exception) {
            throw JwException(
                JwException.Kind.NETWORK,
                "连不上学校教务系统（${e.message}）。学校域名对境外网络不通，请切换到国内网络或校园网后重试。"
            )
        } finally {
            conn.disconnect()
        }
    }

    suspend fun fetchHtml(path: String): String {
        val bytes = fetchBytes(path)
        val html = decode(bytes)
        if (HtmlParser.isLoginOrErrorPage(html)) {
            throw JwException(JwException.Kind.SESSION_EXPIRED, "登录已失效，请重新登录教务系统。")
        }
        return html
    }

    suspend fun fetchTimetable(semester: String): TimetableResult {
        var path = "/jsxsd/xskb/xskb_list.do"
        if (semester.isNotEmpty()) {
            path += "?xnxq01id=" + URLEncoder.encode(semester, "UTF-8") + "&zc="
        }
        val html = fetchHtml(path)
        val result = HtmlParser.parseTimetable(html)
        if (result.courses.isEmpty() && result.semesters.isEmpty()) {
            throw JwException(JwException.Kind.PARSE, "课表页面结构与预期不符。")
        }
        return result
    }

    /** 个人信息页上的「第N周/M周」标签，用来校准第 1 周的周一。 */
    suspend fun fetchCurrentWeek(): Pair<Int, Int>? {
        val paths = listOf(
            "/jsxsd/framework/xsMain.jsp",
            "/jsxsd/framework/main_index_loadkb.jsp"
        )
        for (path in paths) {
            val html = runCatching { fetchHtml(path) }.getOrNull() ?: continue
            val week = HtmlParser.parseCurrentWeek(html)
            if (week != null) return week
        }
        return null
    }

    suspend fun fetchProfile(): StudentProfile? {
        val paths = listOf(
            "/jsxsd/grxx/xsxx",
            "/jsxsd/grxx/xsxx.do",
            "/jsxsd/framework/xsMain.jsp"
        )
        for (path in paths) {
            val html = runCatching { fetchHtml(path) }.getOrNull() ?: continue
            val profile = HtmlParser.parseProfile(html)
            if (profile != null) return profile
        }
        return null
    }

    suspend fun fetchGrades(): List<GradeItem> {
        val frame = fetchHtml("/jsxsd/kscj/cjcx_frm")
        var items = HtmlParser.parseGrades(frame)
        if (items.isEmpty()) {
            val src = HtmlParser.iframeSource(frame)
            if (src != null) {
                val listPath = if (src.startsWith("http")) src else normalise(src)
                items = HtmlParser.parseGrades(fetchHtml(listPath))
            }
        }
        if (items.isEmpty()) {
            throw JwException(JwException.Kind.PARSE, "成绩列表结构未确认。")
        }
        return items
    }

    suspend fun fetchCaptcha(discovered: String): ByteArray? = withContext(Dispatchers.IO) {
        val path = when {
            discovered.isEmpty() ->
                "/jsxsd/verifycode.servlet?t=" + System.currentTimeMillis() / 1000
            discovered.startsWith("http") -> discovered
            else -> discovered
        }
        runCatching { fetchBytes(path) }.getOrNull()
    }

    private fun normalise(src: String): String =
        if (src.startsWith("/")) src else "/jsxsd/kscj/" + src
}
