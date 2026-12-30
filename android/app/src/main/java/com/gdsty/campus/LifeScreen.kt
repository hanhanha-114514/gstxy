package com.gdsty.campus

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private data class LifeItem(
    val title: String,
    val desc: String,
    val badge: String,
    val open: (Context) -> Unit
)

@Composable
fun LifeScreen() {
    val context = LocalContext.current
    val palette = LocalPalette.current
    val items = listOf(
        LifeItem("电费 · 完美校园", "微信 / 支付宝小程序缴电费", "电") { ctx ->
            copyText(ctx, "完美校园")
            openUrl(ctx, "weixin://")
        },
        LifeItem("洗衣机 · 胖乖生活", "微信扫一扫连接洗衣机", "洗") { ctx ->
            openUrl(ctx, "weixin://scanqrcode")
        },
        LifeItem("热水 · 一合物联", "微信扫一扫打开热水小程序", "水") { ctx ->
            openUrl(ctx, "weixin://scanqrcode")
        },
        LifeItem("取件码 · 拼多多", "直接打开拼多多取件码页面", "包") { ctx ->
            openApp(
                ctx,
                "pinduoduo://com.xunmeng.pinduoduo/mdkd/package?tab=ID_CODE&entry_source=11",
                "https://mobile.yangkeduo.com"
            )
        },
        LifeItem("学习通", "课程、作业与签到", "学") { ctx ->
            openApp(ctx, "chaoxing://", "https://i.chaoxing.com")
        },
        LifeItem("第二课堂", "二课活动与学分", "二") { ctx ->
            copyText(ctx, "第二课堂")
            openUrl(ctx, "weixin://")
        },
        LifeItem("离校报备 · AIC", "周末离校报备与审核状态", "报") { ctx ->
            openUrl(ctx, "https://aic.gdsty.edu.cn/xsgl/xs/login/login.aspx")
        }
    )

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp)
    ) {
        Spacer(Modifier.height(14.dp))
        ScreenHeader("生活", "广东生态工程职业学院 · 校园生活服务")
        Spacer(Modifier.height(12.dp))
        items.forEach { item ->
            GlassCard(padding = 14) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .clickable { item.open(context) },
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(36.dp)
                            .clip(RoundedCornerShape(11.dp))
                            .background(palette.accentSoft),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            item.badge,
                            fontSize = 15.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = palette.accent
                        )
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            item.title,
                            fontSize = 15.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = palette.ink
                        )
                        Spacer(Modifier.height(2.dp))
                        Text(item.desc, fontSize = 11.sp, color = palette.secondary)
                    }
                    Text("打开", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = palette.accent)
                }
            }
            Spacer(Modifier.height(10.dp))
        }
        Spacer(Modifier.height(10.dp))
        Text(
            "以上入口会跳转微信 / 拼多多等 App，未安装时会打开对应网页。",
            fontSize = 11.sp,
            color = palette.secondary
        )
        Spacer(Modifier.height(24.dp))
    }
}

private fun openUrl(context: Context, url: String) {
    try {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    } catch (e: ActivityNotFoundException) {
        // 没有可处理该链接的应用，忽略
    } catch (e: Exception) {
        // 忽略
    }
}

private fun openApp(context: Context, scheme: String, fallback: String) {
    try {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(scheme))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    } catch (e: ActivityNotFoundException) {
        openUrl(context, fallback)
    } catch (e: Exception) {
        openUrl(context, fallback)
    }
}

private fun copyText(context: Context, text: String) {
    val manager = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    manager.setPrimaryClip(ClipData.newPlainText(text, text))
}
