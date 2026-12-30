package com.gdsty.campus

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import kotlinx.coroutines.launch

private data class PeriodBlock(val label: String, val periods: IntRange)

private val periodBlocks = listOf(
    PeriodBlock("1-2", 1..2),
    PeriodBlock("3-4", 3..4),
    PeriodBlock("中午", 13..14),
    PeriodBlock("5-6", 5..6),
    PeriodBlock("7-8", 7..8),
    PeriodBlock("9-10", 9..10),
    PeriodBlock("11-12", 11..12)
)

private fun blockIndex(period: Int): Int {
    if (period == 13 || period == 14) return 2
    val row = (maxOf(period, 1) - 1) / 2
    val index = if (row <= 1) row else row + 1
    return index.coerceIn(0, periodBlocks.size - 1)
}

private data class GridSlot(val startIndex: Int, val span: Int, val courses: List<Course>)

@Composable
fun WeekScreen(store: ScheduleStore) {
    val palette = LocalPalette.current
    val scope = rememberCoroutineScope()
    var selectedWeek by remember { mutableStateOf(store.currentWeek) }
    var viewMode by remember { mutableStateOf(Prefs.string("schedule.viewMode", "grid")) }
    var selectedCourse by remember { mutableStateOf<Course?>(null) }
    var showSemesterMenu by remember { mutableStateOf(false) }
    val stripState = rememberLazyListState()

    LaunchedEffect(store.currentWeek) { selectedWeek = store.currentWeek }
    LaunchedEffect(selectedWeek) {
        val target = (selectedWeek - 1).coerceIn(0, (store.totalWeeks - 1).coerceAtLeast(0))
        stripState.animateScrollToItem(target)
    }

    Column(Modifier.fillMaxSize()) {
        Column(Modifier.padding(horizontal = 18.dp)) {
            Spacer(Modifier.height(14.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("课程表", fontSize = 26.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
                Spacer(Modifier.weight(1f))
                if (selectedWeek != store.currentWeek) {
                    TextAction("回到本周") { selectedWeek = store.currentWeek }
                }
                Box {
                    Text(
                        text = store.semester.ifEmpty { "学期" } + " ▾",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium,
                        color = palette.accent,
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable { showSemesterMenu = true }
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    )
                    DropdownMenu(
                        expanded = showSemesterMenu,
                        onDismissRequest = { showSemesterMenu = false }
                    ) {
                        store.semesters.forEach { semester ->
                            DropdownMenuItem(
                                text = { Text(semester, fontSize = 13.sp) },
                                onClick = {
                                    showSemesterMenu = false
                                    scope.launch { store.changeSemester(semester) }
                                }
                            )
                        }
                    }
                }
            }
        }

        Spacer(Modifier.height(8.dp))
        LazyRow(state = stripState) {
            items((1..maxOf(store.totalWeeks, 1)).toList()) { week ->
                WeekChip(week = week, selected = week == selectedWeek, current = week == store.currentWeek) {
                    selectedWeek = week
                }
            }
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text("第 $selectedWeek 周", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
                Text("${weekCourseCount(store, selectedWeek)} 门课程", fontSize = 11.sp, color = palette.secondary)
            }
            Spacer(Modifier.weight(1f))
            SegmentRow(listOf("列表", "网格"), if (viewMode == "list") 0 else 1) { index ->
                viewMode = if (index == 0) "list" else "grid"
                Prefs.put("schedule.viewMode", viewMode)
            }
        }

        if (store.error != null) {
            Text(
                store.error ?: "",
                fontSize = 11.sp,
                color = androidx.compose.ui.graphics.Color(0xFFD0873B),
                modifier = Modifier.padding(horizontal = 18.dp, vertical = 2.dp)
            )
        }

        if (viewMode == "grid") {
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 10.dp)
            ) {
                if (store.courses.isEmpty()) {
                    Spacer(Modifier.height(10.dp))
                    GlassCard {
                        EmptyHint("还没有课表数据", "点「今日」页右上角的刷新，从教务系统拉取课表。")
                    }
                } else {
                    WeekGrid(store, selectedWeek) { selectedCourse = it }
                }
                Spacer(Modifier.height(24.dp))
            }
        } else {
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 18.dp)
            ) {
                Spacer(Modifier.height(4.dp))
                for (weekday in 1..7) {
                    DaySection(store, selectedWeek, weekday) { selectedCourse = it }
                    Spacer(Modifier.height(10.dp))
                }
                Spacer(Modifier.height(16.dp))
            }
        }
    }

    selectedCourse?.let { course ->
        CourseDetailDialog(course) { selectedCourse = null }
    }
}

@Composable
private fun WeekChip(week: Int, selected: Boolean, current: Boolean, onClick: () -> Unit) {
    val palette = LocalPalette.current
    val background = when {
        selected -> palette.accent
        current -> palette.accentSoft
        else -> palette.card
    }
    val textColor = when {
        selected -> androidx.compose.ui.graphics.Color.White
        current -> palette.accent
        else -> palette.secondary
    }
    Column(
        modifier = Modifier
            .padding(horizontal = 4.dp, vertical = 6.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(background)
            .clickable { onClick() }
            .width(40.dp)
            .height(46.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Text(
            "$week",
            fontSize = 15.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            color = textColor
        )
        Text(
            if (current) "本周" else "周",
            fontSize = 9.sp,
            color = if (selected) androidx.compose.ui.graphics.Color.White.copy(alpha = 0.8f) else textColor
        )
    }
}

private fun weekCourseCount(store: ScheduleStore, week: Int): Int =
    store.courses.filter { it.matchesWeek(week) }.map { it.name }.distinct().size

@Composable
private fun WeekGrid(store: ScheduleStore, week: Int, onSelect: (Course) -> Unit) {
    val palette = LocalPalette.current
    val slotHeight = 62
    val spacing = 3
    val totalHeight = (slotHeight * periodBlocks.size + spacing * (periodBlocks.size - 1)).dp
    val todayWeekday = if (week == store.currentWeek) LocalDate.now().dayOfWeek.value else 0

    Column(
        Modifier
            .fillMaxWidth()
            .padding(top = 6.dp)
            .clip(RoundedCornerShape(18.dp))
            .background(palette.card)
            .padding(vertical = 10.dp, horizontal = 6.dp)
    ) {
        Row(Modifier.fillMaxWidth()) {
            Box(Modifier.width(38.dp))
            for (weekday in 1..7) {
                val isToday = weekday == todayWeekday
                Column(
                    modifier = Modifier.weight(1f),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        weekdayName(weekday),
                        fontSize = 11.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = if (isToday) palette.accent else palette.ink
                    )
                    Text(
                        dateLabel(store, week, weekday),
                        fontSize = 9.sp,
                        color = if (isToday) palette.accent else palette.secondary
                    )
                }
            }
        }
        Spacer(Modifier.height(6.dp))
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
            Column(
                modifier = Modifier
                    .width(38.dp)
                    .height(totalHeight),
                verticalArrangement = Arrangement.spacedBy(spacing.dp)
            ) {
                periodBlocks.forEach { block ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(slotHeight.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center
                    ) {
                        Text(
                            block.label,
                            fontSize = 9.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = palette.secondary
                        )
                        Text(
                            PeriodClock.text(PeriodClock.start(block.periods.first)),
                            fontSize = 8.sp,
                            color = palette.secondary.copy(alpha = 0.75f)
                        )
                    }
                }
            }
            for (weekday in 1..7) {
                GridColumn(
                    store = store,
                    week = week,
                    weekday = weekday,
                    slotHeight = slotHeight,
                    spacing = spacing,
                    totalHeight = totalHeight,
                    isToday = weekday == todayWeekday,
                    onSelect = onSelect
                )
            }
        }
    }
}

@Composable
private fun RowScope.GridColumn(
    store: ScheduleStore,
    week: Int,
    weekday: Int,
    slotHeight: Int,
    spacing: Int,
    totalHeight: androidx.compose.ui.unit.Dp,
    isToday: Boolean,
    onSelect: (Course) -> Unit
) {
    val palette = LocalPalette.current
    val slots = gridSlots(store, week, weekday)
    Box(
        Modifier
            .weight(1f)
            .height(totalHeight)
    ) {
        Column(
            Modifier.fillMaxSize(),
            verticalArrangement = Arrangement.spacedBy(spacing.dp)
        ) {
            repeat(periodBlocks.size) {
                Box(
                    Modifier
                        .fillMaxWidth()
                        .height(slotHeight.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(
                            if (isToday) palette.accent.copy(alpha = 0.08f)
                            else palette.bg.copy(alpha = 0.6f)
                        )
                )
            }
        }
        slots.forEach { slot ->
            val name = slot.courses.firstOrNull()?.name ?: ""
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .offset(y = (slot.startIndex * (slotHeight + spacing)).dp)
                    .height((slot.span * slotHeight + (slot.span - 1) * spacing).dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(courseColor(name))
                    .clickable { slot.courses.firstOrNull()?.let(onSelect) }
                    .padding(horizontal = 2.dp, vertical = 4.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                slot.courses.take(2).forEach { course ->
                    Text(
                        course.name,
                        fontSize = 9.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = palette.ink,
                        textAlign = TextAlign.Center,
                        maxLines = 2,
                        lineHeight = 11.sp
                    )
                    if (course.location.isNotEmpty()) {
                        Text(
                            course.location,
                            fontSize = 8.sp,
                            color = palette.ink.copy(alpha = 0.7f),
                            textAlign = TextAlign.Center,
                            maxLines = 1
                        )
                    }
                }
            }
        }
    }
}

private fun gridSlots(store: ScheduleStore, week: Int, weekday: Int): List<GridSlot> {
    val grouped = store.coursesFor(week, weekday).groupBy { blockIndex(it.startPeriod) }
    return grouped.keys.sorted().map { index ->
        val items = grouped[index]?.sortedBy { it.startMinutes } ?: emptyList()
        var span = 1
        for (course in items) {
            val last = blockIndex(maxOf(course.startPeriod, course.endPeriod))
            span = maxOf(span, minOf(last - index + 1, periodBlocks.size - index))
        }
        GridSlot(index, maxOf(1, span), items)
    }
}

private fun dateLabel(store: ScheduleStore, week: Int, weekday: Int): String {
    val date = store.dateFor(week, weekday)
    return "${date.monthValue}/${date.dayOfMonth}"
}

@Composable
private fun DaySection(
    store: ScheduleStore,
    week: Int,
    weekday: Int,
    onSelect: (Course) -> Unit
) {
    val palette = LocalPalette.current
    val dayCourses = store.coursesFor(week, weekday)
    val today = LocalDate.now()
    val isToday = week == store.currentWeek && weekday == today.dayOfWeek.value
    val date = store.dateFor(week, weekday)

    GlassCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                weekdayName(weekday),
                fontSize = 15.sp,
                fontWeight = FontWeight.SemiBold,
                color = if (isToday) palette.accent else palette.ink
            )
            Spacer(Modifier.width(8.dp))
            Text("${date.monthValue}/${date.dayOfMonth}", fontSize = 12.sp, color = palette.secondary)
            if (isToday) {
                Spacer(Modifier.width(8.dp))
                Text(
                    "今天",
                    fontSize = 10.sp,
                    color = androidx.compose.ui.graphics.Color.White,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(palette.accent)
                        .padding(horizontal = 6.dp, vertical = 1.dp)
                )
            }
            Spacer(Modifier.weight(1f))
            if (dayCourses.isNotEmpty()) {
                Text("${dayCourses.size} 节课", fontSize = 11.sp, color = palette.secondary)
            }
        }
        Spacer(Modifier.height(4.dp))
        if (dayCourses.isEmpty()) {
            Text(
                if (isToday) "今天没有课，休息一下" else "这一天没有课",
                fontSize = 13.sp,
                color = palette.secondary,
                modifier = Modifier.padding(vertical = 6.dp)
            )
        } else {
            dayCourses.forEachIndexed { index, course ->
                CourseRowItem(course) { onSelect(course) }
                if (index < dayCourses.size - 1) Hairline()
            }
        }
    }
}

@Composable
private fun CourseDetailDialog(course: Course, onDismiss: () -> Unit) {
    val palette = LocalPalette.current
    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Column {
                Text(course.name, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
                Spacer(Modifier.height(4.dp))
                Text(
                    "${course.timeRangeText} · ${course.periodText}",
                    fontSize = 12.sp,
                    color = palette.secondary
                )
            }
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                InfoRow("地点", course.location.ifEmpty { "未填写" })
                InfoRow("教师", course.teacher.ifEmpty { "未填写" })
                InfoRow("周次", course.weeksText.ifEmpty { "每周" })
                if (course.adjustMark.isNotEmpty()) {
                    InfoRow("调课", if (course.adjustMark == "P") "部分周次调课" else "整体调课")
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text("完成") }
        }
    )
}
