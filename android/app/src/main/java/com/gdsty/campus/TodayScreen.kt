package com.gdsty.campus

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
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.text.SimpleDateFormat
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.util.Date
import java.util.Locale

@Composable
fun TodayScreen(store: ScheduleStore, onRefresh: () -> Unit) {
    val palette = LocalPalette.current
    var electricity by remember { mutableStateOf(Prefs.string("home.electricity")) }
    var pickup by remember { mutableStateOf(Prefs.string("home.pickup")) }
    var electricityDraft by remember { mutableStateOf("") }
    var pickupDraft by remember { mutableStateOf("") }
    var editElectricity by remember { mutableStateOf(false) }
    var editPickup by remember { mutableStateOf(false) }

    val today = store.todayCourses()
    val nowMinutes = LocalTime.now().let { it.hour * 60 + it.minute }
    val nextCourse = today.firstOrNull { it.startMinutes > nowMinutes } ?: today.firstOrNull()

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp)
    ) {
        Spacer(Modifier.height(14.dp))
        Text(
            LocalDate.now().format(DateTimeFormatter.ofPattern("M月d日 EEEE", Locale.CHINA)),
            fontSize = 12.sp,
            color = palette.secondary
        )
        Spacer(Modifier.height(4.dp))
        ScreenHeader(
            title = "第 ${store.currentWeek} 周",
            trailing = {
                TextAction(if (store.loading) "刷新中…" else "刷新", onRefresh)
            }
        )
        Spacer(Modifier.height(2.dp))
        Text(
            "${store.semester.ifEmpty { "未同步" }} 学期 · 共 ${store.totalWeeks} 周",
            fontSize = 12.sp,
            color = palette.secondary
        )

        if (store.error != null) {
            Spacer(Modifier.height(12.dp))
            GlassCard(padding = 14) {
                Text(
                    store.error ?: "",
                    fontSize = 12.sp,
                    color = androidx.compose.ui.graphics.Color(0xFFD0873B)
                )
            }
        }

        Spacer(Modifier.height(12.dp))
        GlassCard {
            Text("最近一节课", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = palette.secondary)
            Spacer(Modifier.height(6.dp))
            if (nextCourse != null) {
                Text(
                    nextCourse.name.ifEmpty { "课程" },
                    fontSize = 20.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = palette.ink
                )
                Spacer(Modifier.height(4.dp))
                Text(
                    listOf(
                        nextCourse.timeRangeText,
                        nextCourse.location,
                        nextCourse.teacher
                    ).filter { it.isNotEmpty() }.joinToString(" · "),
                    fontSize = 12.sp,
                    color = palette.secondary
                )
            } else {
                Text(
                    if (store.courses.isEmpty()) "还没有课表数据" else "今天没有课了",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Medium,
                    color = palette.ink
                )
            }
        }

        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            GlassCard(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(18.dp))
                    .clickable {
                        electricityDraft = electricity
                        editElectricity = true
                    },
                padding = 14
            ) {
                Text("剩余电量", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = palette.secondary)
                Spacer(Modifier.height(6.dp))
                Text(
                    if (electricity.isEmpty()) "未填写" else "$electricity 度",
                    fontSize = 19.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = palette.ink
                )
                Spacer(Modifier.height(3.dp))
                Text("完美校园查询后填入", fontSize = 10.sp, color = palette.secondary)
            }
            GlassCard(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(18.dp))
                    .clickable {
                        pickupDraft = pickup
                        editPickup = true
                    },
                padding = 14
            ) {
                Text("取件码", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = palette.secondary)
                Spacer(Modifier.height(6.dp))
                Text(
                    if (pickup.isEmpty()) "暂无" else pickup,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = palette.ink,
                    maxLines = 3
                )
                Spacer(Modifier.height(3.dp))
                Text("拼多多等快递取件码", fontSize = 10.sp, color = palette.secondary)
            }
        }

        Spacer(Modifier.height(12.dp))
        GlassCard {
            Text(
                "今日课程 · ${weekdayName(LocalDate.now().dayOfWeek.value)}",
                fontSize = 14.sp,
                fontWeight = FontWeight.SemiBold,
                color = palette.ink
            )
            Spacer(Modifier.height(4.dp))
            if (today.isEmpty()) {
                EmptyHint(
                    title = if (store.courses.isEmpty()) "还没有课表数据" else "今天没课",
                    message = if (store.courses.isEmpty()) "点右上角刷新，从教务系统拉取课表。" else "好好休息，或者提前看看明天的课。"
                )
            } else {
                today.forEachIndexed { index, course ->
                    CourseRowItem(course)
                    if (index < today.size - 1) Hairline()
                }
            }
        }

        if (store.remark.isNotEmpty()) {
            Spacer(Modifier.height(12.dp))
            Text(store.remark, fontSize = 11.sp, color = palette.secondary)
        }
        store.lastUpdated?.let { savedAt ->
            Spacer(Modifier.height(10.dp))
            Text(
                "课表更新于 ${formatStamp(savedAt)} · 共 ${store.courses.size} 门课程",
                fontSize = 11.sp,
                color = palette.secondary
            )
        }
        Spacer(Modifier.height(24.dp))
    }

    if (editElectricity) {
        AlertDialog(
            onDismissRequest = { editElectricity = false },
            title = { Text("剩余电量") },
            text = {
                Column {
                    OutlinedTextField(
                        value = electricityDraft,
                        onValueChange = { electricityDraft = it },
                        placeholder = { Text("例如 23.5") },
                        singleLine = true,
                        shape = RoundedCornerShape(12.dp)
                    )
                    Spacer(Modifier.height(8.dp))
                    Text(
                        "完美校园有微信和支付宝小程序，查到剩余电量（单位：度）后填在这里。",
                        fontSize = 11.sp,
                        color = LocalPalette.current.secondary
                    )
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    electricity = electricityDraft.trim()
                    Prefs.put("home.electricity", electricity)
                    editElectricity = false
                }) { Text("保存") }
            },
            dismissButton = {
                TextButton(onClick = { editElectricity = false }) { Text("取消") }
            }
        )
    }

    if (editPickup) {
        AlertDialog(
            onDismissRequest = { editPickup = false },
            title = { Text("取件码") },
            text = {
                Column {
                    OutlinedTextField(
                        value = pickupDraft,
                        onValueChange = { pickupDraft = it },
                        placeholder = { Text("例如 3-2-5012 菜鸟驿站") },
                        shape = RoundedCornerShape(12.dp)
                    )
                    Spacer(Modifier.height(8.dp))
                    Text(
                        "把拼多多等快递的取件码记在这里，取完清空即可。",
                        fontSize = 11.sp,
                        color = LocalPalette.current.secondary
                    )
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    pickup = pickupDraft.trim()
                    Prefs.put("home.pickup", pickup)
                    editPickup = false
                }) { Text("保存") }
            },
            dismissButton = {
                TextButton(onClick = {
                    pickup = ""
                    Prefs.put("home.pickup", "")
                    editPickup = false
                }) { Text("清空") }
            }
        )
    }
}

fun weekdayName(index: Int): String =
    listOf("周一", "周二", "周三", "周四", "周五", "周六", "周日")
        .getOrElse(index - 1) { "周一" }

private fun formatStamp(millis: Long): String =
    SimpleDateFormat("M月d日 HH:mm", Locale.CHINA).format(Date(millis))
