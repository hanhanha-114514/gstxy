package com.gdsty.campus

import android.annotation.SuppressLint
import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.webkit.CookieManager
import android.webkit.JsResult
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import org.json.JSONObject

/**
 * 学校登录页会用自带的 JS 加密密码，从原生直接 POST 会被判「账号或密码错误」。
 * 这里用一个离屏 WebView 驱动真实表单，既保留学校的加密逻辑，又能用原生输入框。
 */
class LoginEngine(activity: Activity) {

    var captcha by mutableStateOf<Bitmap?>(null)
    var error by mutableStateOf<String?>(null)
    var loadingPage by mutableStateOf(false)
    var loggedIn by mutableStateOf(false)

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var pageReady = false
    private var pending: Credentials? = null

    private data class Credentials(val account: String, val password: String, val code: String)

    @SuppressLint("SetJavaScriptEnabled")
    val webView: WebView = WebView(activity)

    init {
        val manager = CookieManager.getInstance()
        manager.setAcceptCookie(true)
        manager.setAcceptThirdPartyCookies(webView, true)
        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            userAgentString = JwClient.UA
            loadWithOverviewMode = true
            useWideViewPort = true
        }
        webView.webViewClient = object : WebViewClient() {
            override fun onPageFinished(view: WebView?, url: String?) {
                val target = url ?: return
                if (target.contains("xsMain") || target.contains("main.jsp")) {
                    loggedIn = true
                    loadingPage = false
                    WebCookies.pullFromWebView(JwClient.BASE)
                    Prefs.put("jw.loggedIn", true)
                    return
                }
                pageReady = true
                loadingPage = false
                val queued = pending
                if (queued != null) {
                    pending = null
                    fill(queued)
                } else {
                    refreshCaptcha()
                }
            }

            override fun onReceivedError(
                view: WebView?,
                request: WebResourceRequest?,
                error: WebResourceError?
            ) {
                if (request?.isForMainFrame == true) {
                    loadingPage = false
                    pageReady = false
                    this@LoginEngine.error = "连不上教务系统，请切换到国内网络或校园网后重试。"
                }
            }
        }
        webView.webChromeClient = object : WebChromeClient() {
            override fun onJsAlert(
                view: WebView?,
                url: String?,
                message: String?,
                result: JsResult?
            ): Boolean {
                // 教务系统用 alert 报错：密码错误 / 验证码错误 等
                if (!message.isNullOrEmpty()) error = message
                result?.confirm()
                return true
            }
        }
    }

    fun start() {
        if (pageReady || loadingPage) return
        loadingPage = true
        webView.loadUrl(JwClient.BASE + "/jsxsd/")
    }

    fun submit(account: String, password: String, code: String) {
        error = null
        val credentials = Credentials(account, password, code)
        if (!pageReady) {
            pending = credentials
            start()
            return
        }
        fill(credentials)
    }

    fun refreshCaptcha() {
        WebCookies.pullFromWebView(JwClient.BASE)
        webView.evaluateJavascript(
            "(function(){var i=document.querySelector('img[src*=verifycode]," +
                "img[src*=VerifyCode],img[id*=SafeCode],img[src*=randcode]');" +
                "return i?i.src:'';})()"
        ) { raw ->
            val text = raw ?: ""
            val discovered = if (text.isEmpty() || text == "null") {
                ""
            } else {
                text.trim().trim('"').replace("\\/", "/")
            }
            loadCaptcha(discovered)
        }
    }

    private fun loadCaptcha(discovered: String) {
        scope.launch {
            val bytes = JwClient.fetchCaptcha(discovered)
            if (bytes != null && bytes.isNotEmpty()) {
                val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                if (bitmap != null) captcha = bitmap
            }
        }
    }

    private fun fill(credentials: Credentials) {
        val js = TEMPLATE
            .replace("__ACCOUNT__", JSONObject.quote(credentials.account))
            .replace("__PASSWORD__", JSONObject.quote(credentials.password))
            .replace("__CODE__", JSONObject.quote(credentials.code))
        webView.evaluateJavascript(js) { raw ->
            val outcome = raw?.trim('"') ?: ""
            when (outcome) {
                "nofields" -> error = "教务登录页结构未识别，请改用「网页登录」。"
                "nosubmit" -> error = "未能提交登录表单，请改用「网页登录」。"
            }
        }
    }

    private companion object {
        val TEMPLATE = """
            (function(){
              var d=document;
              function q(list){for(var i=0;i<list.length;i++){var e=d.querySelector(list[i]);if(e)return e;}return null;}
              var a=q(['input[name="userAccount"]','#userAccount','input[id*=account]']);
              var p=q(['input[name="userPassword"]','#userPassword','input[type=password]']);
              var c=q(['input[name="RANDOMCODE"]','#RANDOMCODE','input[id*=randcode]','input[id*=code]']);
              if(!a||!p)return 'nofields';
              a.value=__ACCOUNT__;p.value=__PASSWORD__;
              if(c)c.value=__CODE__;
              var b=q(['#loginButton','input[type=submit]','button[type=submit]','a.btn-login','.login-btn']);
              if(b){b.click();return 'clicked';}
              if(a.form&&a.form.requestSubmit){a.form.requestSubmit();return 'requestSubmit';}
              if(a.form){a.form.submit();return 'formSubmit';}
              return 'nosubmit';
            })()
        """.trimIndent()
    }
}
