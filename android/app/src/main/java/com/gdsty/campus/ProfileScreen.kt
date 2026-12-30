package com.gdsty.campus

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat

@Composable
fun ProfileScreen(
    store: ScheduleStore,
    appearanceMode: String,
    onAppearanceChange: (String) -> Unit,
    onRefresh: () -> Unit,
    onLogout: () -> Unit
) {
    val palette = LocalPalette.current
    val context = LocalContext.current
    var nickname by remember { mutableStateOf(Prefs.string("profile.nickname")) }
    var nicknameDraft by remember { mutableStateOf("") }
    var showNicknameDialog by remember { mutableStateOf(false) }
    var showLogoutDialog by remember { mutableStateOf(false) }
    var remindersEnabled by remember { mutableStateOf(Prefs.bool("reminders.enabled", true)) }
    var lead by remember {
        mutableStateOf(Prefs.int("reminders.leadMinutes", 30).let { if (it <= 0) 30 else it })
    }
    var showLeadMenu by remember { mutableStateOf(false) }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) Reminders.reschedule(context, store)
    }

    val displayName = nickname.trim().ifEmpty {
        store.profile?.name?.takeIf { it.isNotEmpty() } ?: "同学"
    }
    val subtitle = listOfNotNull(
        store.profile?.major?.takeIf { it.isNotEmpty() },
        store.profile?.className?.takeIf { it.isNotEmpty() }
    ).joinToString(" · ").ifEmpty { "广东生态工程职业学院" }

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp)
    ) {
        Spacer(Modifier.height(14.dp))
        ScreenHeader("我的")
        Spacer(Modifier.height(12.dp))

        GlassCard {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(56.dp)
                        .clip(CircleShape)
                        .background(
                            Brush.linearGradient(
                                listOf(palette.accent, palette.accent.copy(alpha = 0.55f))
                            )
                        ),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        displayName.take(1),
                        fontSize = 22.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color.White
                    )
                }
                Spacer(Modifier.width(14.dp))
                Column(Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            displayName,
                            fontSize = 19.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = palette.ink,
                            maxLines = 1
                        )
                        Spacer(Modifier.width(8.dp))
                        Text(
                            "修改",
                            fontSize = 11.sp,
                            color = palette.accent,
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .clickable {
                                    nicknameDraft = nickname
                                    showNicknameDialog = true
                                }
                                .padding(horizontal = 6.dp, vertical = 2.dp)
                        )
                    }
                    Spacer(Modifier.height(3.dp))
                    Text(subtitle, fontSize = 12.sp, color = palette.secondary, maxLines = 2)
                }
            }
            Spacer(Modifier.height(12.dp))
            Hairline()
            Spacer(Modifier.height(12.dp))
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                store.profile?.let { profile ->
                    if (profile.studentID.isNotEmpty()) InfoRow("学号", profile.studentID)
                    if (profile.college.isNotEmpty()) InfoRow("学院", profile.college)
                    if (profile.major.isNotEmpty()) InfoRow("专业", profile.major)
                    if (profile.className.isNotEmpty()) InfoRow("班级", profile.className)
                    if (profile.grade.isNotEmpty()) InfoRow("年级", profile.grade)
                }
                InfoRow(
                    "学期",
                    if (store.semester.isEmpty()) "未同步"
                    else "${store.semester} · 第 ${store.currentWeek} 周"
                )
                if (store.profile == null) {
                    Text(
                        "教务个人信息未读取成功，刷新或重新登录后再试。",
                        fontSize = 11.sp,
                        color = palette.secondary
                    )
                }
            }
        }

        Spacer(Modifier.height(12.dp))
        GlassCard {
            Text("外观主题", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
            Spacer(Modifier.height(10.dp))
            SegmentRow(
                listOf("跟随系统", "浅色", "深色"),
                when (appearanceMode) {
                    "light" -> 1
                    "dark" -> 2
                    else -> 0
                }
            ) { index ->
                onAppearanceChange(
                    when (index) {
                        1 -> "light"
                        2 -> "dark"
                        else -> "system"
                    }
                )
            }
        }

        Spacer(Modifier.height(12.dp))
        GlassCard {
            Text("上课提醒", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
            Spacer(Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("课前本地通知", fontSize = 14.sp, color = palette.ink)
                    Text("按课表自动安排未来 14 天", fontSize = 11.sp, color = palette.secondary)
                }
                Switch(
                    checked = remindersEnabled,
                    onCheckedChange = { checked ->
                        remindersEnabled = checked
                        Prefs.put("reminders.enabled", checked)
                        if (!checked) {
                            Reminders.reschedule(context, store)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            ContextCompat.checkSelfPermission(
                                context, Manifest.permission.POST_NOTIFICATIONS
                            ) != PackageManager.PERMISSION_GRANTED
                        ) {
                            permissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                        } else {
                            Reminders.reschedule(context, store)
                        }
                    }
                )
            }
            Spacer(Modifier.height(6.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("提前时间", fontSize = 14.sp, color = palette.ink)
                Spacer(Modifier.weight(1f))
                Box {
                    Text(
                        "$lead 分钟",
                        fontSize = 14.sp,
                        color = palette.accent,
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable { showLeadMenu = true }
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    )
                    DropdownMenu(expanded = showLeadMenu, onDismissRequest = { showLeadMenu = false }) {
                        listOf(15, 30, 45, 60).forEach { minutes ->
                            DropdownMenuItem(
                                text = { Text("$minutes 分钟", fontSize = 13.sp) },
                                onClick = {
                                    showLeadMenu = false
                                    lead = minutes
                                    Prefs.put("reminders.leadMinutes", minutes)
                                    Reminders.reschedule(context, store)
                                }
                            )
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(12.dp))
        GlassCard {
            Text(
                if (store.loading) "刷新中…" else "刷新课表与个人信息",
                fontSize = 14.sp,
                color = palette.accent,
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(8.dp))
                    .clickable { if (!store.loading) onRefresh() }
                    .padding(vertical = 6.dp)
            )
            Spacer(Modifier.height(8.dp))
            Hairline()
            Spacer(Modifier.height(8.dp))
            Text(
                "退出登录",
                fontSize = 14.sp,
                color = Color(0xFFC0524A),
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(8.dp))
                    .clickable { showLogoutDialog = true }
                    .padding(vertical = 6.dp)
            )
        }

        Spacer(Modifier.height(14.dp))
        Text(
            "广生态校园 1.0 · 数据来自学校教务系统，以老师通知为准。",
            fontSize = 11.sp,
            color = palette.secondary
        )
        Spacer(Modifier.height(24.dp))
    }

    if (showNicknameDialog) {
        AlertDialog(
            onDismissRequest = { showNicknameDialog = false },
            title = { Text("设置昵称") },
            text = {
                Column {
                    OutlinedTextField(
                        value = nicknameDraft,
                        onValueChange = { nicknameDraft = it },
                        placeholder = { Text("昵称") },
                        singleLine = true,
                        shape = RoundedCornerShape(12.dp)
                    )
                    Spacer(Modifier.height(8.dp))
                    Text(
                        "昵称只在本机显示，不会上传到任何服务器。",
                        fontSize = 11.sp,
                        color = palette.secondary
                    )
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    nickname = nicknameDraft.trim()
                    Prefs.put("profile.nickname", nickname)
                    showNicknameDialog = false
                }) { Text("保存") }
            },
            dismissButton = {
                TextButton(onClick = {
                    nickname = ""
                    Prefs.put("profile.nickname", "")
                    showNicknameDialog = false
                }) { Text("恢复姓名") }
            }
        )
    }

    if (showLogoutDialog) {
        AlertDialog(
            onDismissRequest = { showLogoutDialog = false },
            title = { Text("退出登录？") },
            text = {
                Text(
                    "将清除本机保存的教务登录会话，课表缓存保留。",
                    fontSize = 13.sp,
                    color = palette.secondary
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    showLogoutDialog = false
                    CookieJar.clear()
                    Prefs.put("jw.loggedIn", false)
                    onLogout()
                }) { Text("退出") }
            },
            dismissButton = {
                TextButton(onClick = { showLogoutDialog = false }) { Text("取消") }
            }
        )
    }
}
