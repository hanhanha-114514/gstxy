package com.gdsty.campus

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

@Composable
fun GradesScreen() {
    var segment by remember { mutableStateOf(0) }
    Column(Modifier.fillMaxSize()) {
        Column(Modifier.padding(horizontal = 18.dp)) {
            Spacer(Modifier.height(14.dp))
            ScreenHeader("成绩考试")
            Spacer(Modifier.height(10.dp))
            SegmentRow(listOf("成绩", "考试"), segment) { segment = it }
            Spacer(Modifier.height(10.dp))
        }
        if (segment == 0) {
            GradesContent()
        } else {
            ExamContent()
        }
    }
}

@Composable
private fun GradesContent() {
    val palette = LocalPalette.current
    val scope = rememberCoroutineScope()
    var grades by remember { mutableStateOf<List<GradeItem>>(emptyList()) }
    var loading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var showWeb by remember { mutableStateOf(false) }
    var gradesWeb by remember { mutableStateOf(false) }

    suspend fun load() {
        if (loading) return
        loading = true
        error = null
        try {
            grades = JwClient.fetchGrades()
            showWeb = false
        } catch (e: JwException) {
            error = e.message
            showWeb = true
        } catch (e: Exception) {
            error = e.message
            showWeb = true
        } finally {
            loading = false
        }
    }

    LaunchedEffect(Unit) { load() }

    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp)
    ) {
        if (loading && grades.isEmpty()) {
            Row(
                Modifier
                    .fillMaxWidth()
                    .padding(vertical = 30.dp),
                horizontalArrangement = Arrangement.Center
            ) {
                CircularProgressIndicator(modifier = Modifier.width(22.dp), strokeWidth = 2.dp)
            }
        }

        if (error != null) {
            GlassCard(padding = 14) {
                Text(
                    error ?: "",
                    fontSize = 12.sp,
                    color = androidx.compose.ui.graphics.Color(0xFFD0873B)
                )
                Spacer(Modifier.height(6.dp))
                TextAction("重新获取") { scope.launch { load() } }
            }
            Spacer(Modifier.height(10.dp))
        }

        if (grades.isNotEmpty()) {
            val scores = grades.mapNotNull { it.score.toDoubleOrNull() }
            val credits = grades.mapNotNull { it.credit.toDoubleOrNull() }.sum()
            GlassCard {
                Row(Modifier.fillMaxWidth()) {
                    StatCell("平均分", if (scores.isEmpty()) "--" else "%.1f".format(scores.sum() / scores.size))
                    StatCell("总学分", "%.1f".format(credits))
                    StatCell("课程门数", "${grades.size}")
                }
            }
            Spacer(Modifier.height(10.dp))
            grades.forEach { grade ->
                GlassCard(padding = 14) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(
                                grade.courseName,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Medium,
                                color = palette.ink
                            )
                            Spacer(Modifier.height(3.dp))
                            Text(
                                listOf(
                                    grade.semester,
                                    grade.courseNature,
                                    if (grade.credit.isEmpty()) "" else "${grade.credit} 学分"
                                ).filter { it.isNotEmpty() }.joinToString(" · "),
                                fontSize = 11.sp,
                                color = palette.secondary
                            )
                        }
                        Text(
                            grade.score.ifEmpty { "-" },
                            fontSize = 18.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = palette.accent
                        )
                    }
                }
                Spacer(Modifier.height(8.dp))
            }
        } else if (!loading && error == null) {
            GlassCard { EmptyHint("暂无成绩数据", "等期末成绩公布后再来看看。") }
        }

        if (showWeb) {
            Spacer(Modifier.height(10.dp))
            GlassCard(padding = 14) {
                Text(
                    "原生解析未成功，可以直接在教务页面里查成绩。",
                    fontSize = 12.sp,
                    color = palette.secondary
                )
                Spacer(Modifier.height(10.dp))
                Button(
                    onClick = { gradesWeb = true },
                    shape = RoundedCornerShape(12.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = palette.accent)
                ) { Text("打开教务成绩页", fontSize = 13.sp) }
            }
        }
        Spacer(Modifier.height(24.dp))
    }

    if (gradesWeb) {
        PortalDialog(
            title = "教务成绩",
            url = JwClient.BASE + "/jsxsd/kscj/cjcx_frm",
            onDismiss = { gradesWeb = false }
        )
    }
}

@Composable
private fun RowScope.StatCell(label: String, value: String) {
    val palette = LocalPalette.current
    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontSize = 21.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
        Spacer(Modifier.height(2.dp))
        Text(label, fontSize = 11.sp, color = palette.secondary)
    }
}

@Composable
private fun ExamContent() {
    val palette = LocalPalette.current
    var showWeb by remember { mutableStateOf(false) }
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp)
    ) {
        GlassCard {
            Text("考试安排", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
            Spacer(Modifier.height(6.dp))
            Text(
                "考试安排接口尚未确认，可在教务页面内查看：左侧菜单「考试报名 → 我的考试 → 考试安排查询」。",
                fontSize = 12.sp,
                color = palette.secondary
            )
            Spacer(Modifier.height(12.dp))
            Button(
                onClick = { showWeb = true },
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(containerColor = palette.accent)
            ) { Text("打开教务系统", fontSize = 13.sp) }
        }
        Spacer(Modifier.height(24.dp))
    }
    if (showWeb) {
        PortalDialog(
            title = "考试安排",
            url = JwClient.BASE + "/jsxsd/framework/xsMain.jsp",
            onDismiss = { showWeb = false }
        )
    }
}
