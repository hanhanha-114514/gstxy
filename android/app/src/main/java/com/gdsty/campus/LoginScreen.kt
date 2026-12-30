package com.gdsty.campus

import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties

@Composable
fun LoginScreen(engine: LoginEngine, onLoggedIn: () -> Unit) {
    val palette = LocalPalette.current
    var account by remember { mutableStateOf(Prefs.string("login.account")) }
    var password by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var localError by remember { mutableStateOf<String?>(null) }
    var showWebLogin by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) { engine.start() }

    LaunchedEffect(engine.loggedIn) {
        if (engine.loggedIn) {
            Prefs.put("login.account", account)
            Prefs.put("jw.loggedIn", true)
            busy = false
            onLoggedIn()
        }
    }

    LaunchedEffect(engine.error) {
        if (engine.error != null) busy = false
    }

    Box(Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .statusBarsPadding()
                .padding(horizontal = 22.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Spacer(Modifier.height(58.dp))
            Box(
                modifier = Modifier
                    .size(66.dp)
                    .clip(RoundedCornerShape(20.dp))
                    .background(palette.accentSoft),
                contentAlignment = Alignment.Center
            ) {
                Text("课", fontSize = 28.sp, fontWeight = FontWeight.SemiBold, color = palette.accent)
            }
            Spacer(Modifier.height(18.dp))
            Text("广生态校园", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = palette.ink)
            Spacer(Modifier.height(6.dp))
            Text(
                "广东生态工程职业学院 · 教务系统",
                fontSize = 12.sp,
                color = palette.secondary
            )

            Spacer(Modifier.height(26.dp))
            GlassCard(padding = 18) {
                OutlinedTextField(
                    value = account,
                    onValueChange = { account = it },
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("学号", fontSize = 14.sp) },
                    singleLine = true,
                    shape = RoundedCornerShape(12.dp),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Ascii)
                )
                Spacer(Modifier.height(10.dp))
                OutlinedTextField(
                    value = password,
                    onValueChange = { password = it },
                    modifier = Modifier.fillMaxWidth(),
                    placeholder = { Text("密码", fontSize = 14.sp) },
                    singleLine = true,
                    shape = RoundedCornerShape(12.dp),
                    visualTransformation = PasswordVisualTransformation(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password)
                )
                Spacer(Modifier.height(10.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = code,
                        onValueChange = { code = it },
                        modifier = Modifier.weight(1f),
                        placeholder = { Text("验证码", fontSize = 14.sp) },
                        singleLine = true,
                        shape = RoundedCornerShape(12.dp),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Ascii)
                    )
                    Spacer(Modifier.width(10.dp))
                    Box(
                        modifier = Modifier
                            .size(width = 96.dp, height = 54.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(palette.accentSoft)
                            .clickable { engine.refreshCaptcha() },
                        contentAlignment = Alignment.Center
                    ) {
                        val bitmap = engine.captcha
                        if (bitmap != null) {
                            Image(
                                bitmap = bitmap.asImageBitmap(),
                                contentDescription = "验证码",
                                modifier = Modifier.fillMaxSize(),
                                contentScale = ContentScale.Fit
                            )
                        } else {
                            Text("点击刷新", fontSize = 11.sp, color = palette.secondary)
                        }
                    }
                }

                val errorText = localError ?: engine.error
                if (errorText != null) {
                    Spacer(Modifier.height(10.dp))
                    Text(errorText, fontSize = 12.sp, color = Color(0xFFD0873B))
                }

                Spacer(Modifier.height(16.dp))
                Button(
                    onClick = {
                        val name = account.trim()
                        if (name.isEmpty() || password.isEmpty()) {
                            localError = "请输入学号和密码"
                        } else {
                            localError = null
                            busy = true
                            engine.submit(name, password, code.trim())
                        }
                    },
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(50.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = palette.accent)
                ) {
                    if (busy || engine.loadingPage) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(16.dp),
                            strokeWidth = 2.dp,
                            color = Color.White
                        )
                        Spacer(Modifier.width(8.dp))
                    }
                    Text(
                        text = if (busy) "登录中…" else "登录",
                        fontSize = 16.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color.White
                    )
                }
            }

            Spacer(Modifier.height(14.dp))
            Text(
                text = "网页登录（验证码看不清时）",
                fontSize = 14.sp,
                fontWeight = FontWeight.Medium,
                color = palette.accent,
                modifier = Modifier
                    .clip(RoundedCornerShape(12.dp))
                    .clickable { showWebLogin = true }
                    .padding(horizontal = 16.dp, vertical = 10.dp)
            )
            Spacer(Modifier.height(6.dp))
            Text(
                text = "App 不会保存你的密码；学校域名对境外网络不通，请使用国内网络或校园网。",
                fontSize = 11.sp,
                color = palette.secondary
            )
            Spacer(Modifier.height(36.dp))
        }

        // 离屏但已附着的 WebView，页面脚本才跑得正常
        Box(
            modifier = Modifier
                .size(320.dp, 480.dp)
                .offset(y = 2200.dp)
                .alpha(0.01f)
        ) {
            AndroidView(factory = { engine.webView })
        }
    }

    if (showWebLogin) {
        PortalDialog(
            title = "教务登录",
            url = JwClient.BASE + "/jsxsd/",
            successMarker = "xsMain",
            onDismiss = { showWebLogin = false },
            onSuccess = {
                showWebLogin = false
                Prefs.put("jw.loggedIn", true)
                onLoggedIn()
            }
        )
    }
}

/** 全屏内嵌教务页面，用于网页登录兜底、成绩页兜底和考试安排。 */
@Composable
fun PortalDialog(
    title: String,
    url: String,
    successMarker: String? = null,
    onDismiss: () -> Unit,
    onSuccess: (() -> Unit)? = null
) {
    val palette = LocalPalette.current
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(modifier = Modifier.fillMaxSize(), color = palette.bg) {
            Column(Modifier.fillMaxSize().statusBarsPadding()) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
                    Spacer(Modifier.weight(1f))
                    TextAction("关闭", onDismiss)
                }
                Hairline()
                AndroidView(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                    factory = { context ->
                        WebView(context).apply {
                            settings.javaScriptEnabled = true
                            settings.domStorageEnabled = true
                            settings.userAgentString = JwClient.UA
                            webViewClient = object : WebViewClient() {
                                override fun onPageFinished(view: WebView?, loadedUrl: String?) {
                                    val target = loadedUrl ?: return
                                    if (successMarker != null && target.contains(successMarker)) {
                                        WebCookies.pullFromWebView(JwClient.BASE)
                                        onSuccess?.invoke()
                                    }
                                }
                            }
                            WebCookies.pushToWebView(JwClient.BASE)
                            loadUrl(url)
                        }
                    }
                )
            }
        }
    }
}
