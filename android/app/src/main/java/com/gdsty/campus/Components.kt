package com.gdsty.campus

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.abs

@Composable
fun GlassCard(
    modifier: Modifier = Modifier,
    padding: Int = 16,
    content: @Composable ColumnScope.() -> Unit
) {
    val palette = LocalPalette.current
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(palette.card)
            .border(1.dp, palette.hairline, RoundedCornerShape(18.dp))
            .padding(padding.dp),
        content = content
    )
}

@Composable
fun Hairline(modifier: Modifier = Modifier) {
    val palette = LocalPalette.current
    Box(
        modifier
            .fillMaxWidth()
            .height(1.dp)
            .background(palette.hairline)
    )
}

@Composable
fun ScreenHeader(
    title: String,
    subtitle: String? = null,
    trailing: @Composable RowScope.() -> Unit = {}
) {
    val palette = LocalPalette.current
    Column(Modifier.fillMaxWidth()) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                text = title,
                fontSize = 26.sp,
                fontWeight = FontWeight.SemiBold,
                color = palette.ink
            )
            Spacer(Modifier.width(8.dp))
            Box(Modifier.weight(1f))
            trailing()
        }
        if (subtitle != null) {
            Spacer(Modifier.height(2.dp))
            Text(subtitle, fontSize = 12.sp, color = palette.secondary)
        }
    }
}

@Composable
fun TextAction(text: String, onClick: () -> Unit) {
    val palette = LocalPalette.current
    Text(
        text = text,
        fontSize = 13.sp,
        fontWeight = FontWeight.Medium,
        color = palette.accent,
        modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .clickable { onClick() }
            .padding(horizontal = 8.dp, vertical = 4.dp)
    )
}

@Composable
fun SegmentRow(options: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    val palette = LocalPalette.current
    Row(
        Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(palette.accentSoft)
            .padding(3.dp),
        horizontalArrangement = Arrangement.spacedBy(3.dp)
    ) {
        options.forEachIndexed { index, option ->
            val active = index == selected
            Text(
                text = option,
                fontSize = 12.sp,
                fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
                color = if (active) palette.ink else palette.secondary,
                modifier = Modifier
                    .clip(RoundedCornerShape(9.dp))
                    .background(if (active) palette.card else Color.Transparent)
                    .clickable { onSelect(index) }
                    .padding(horizontal = 14.dp, vertical = 6.dp)
            )
        }
    }
}

@Composable
fun Tag(text: String, color: Color = LocalPalette.current.accent) {
    Text(
        text = text,
        fontSize = 10.sp,
        fontWeight = FontWeight.Medium,
        color = color,
        modifier = Modifier
            .clip(RoundedCornerShape(50))
            .border(1.dp, color.copy(alpha = 0.45f), RoundedCornerShape(50))
            .padding(horizontal = 6.dp, vertical = 1.dp)
    )
}

private val lightCourseColors = listOf(
    Color(0xFFD8E4F7), Color(0xFFD7EDDF), Color(0xFFFBE7D2), Color(0xFFF7DDE3),
    Color(0xFFE3DFF7), Color(0xFFFAF1CE), Color(0xFFD6EEF0), Color(0xFFE6E9ED)
)

private val darkCourseColors = listOf(
    Color(0xFF2B3D57), Color(0xFF27473A), Color(0xFF57432B), Color(0xFF55333C),
    Color(0xFF3C3655), Color(0xFF4E4A27), Color(0xFF234A4C), Color(0xFF3C414A)
)

/** 同一门课在列表和网格里颜色一致，深浅色各自一套。 */
@Composable
fun courseColor(name: String): Color {
    val palette = if (LocalIsDark.current) darkCourseColors else lightCourseColors
    var hash = 0
    for (ch in name) hash = (hash * 31 + ch.code) % 100000
    return palette[abs(hash) % palette.size]
}

@Composable
fun CourseRowItem(course: Course, onClick: (() -> Unit)? = null) {
    val palette = LocalPalette.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .then(
                if (onClick != null) {
                    Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .clickable { onClick() }
                } else Modifier
            )
            .padding(vertical = 7.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(
            Modifier
                .size(width = 4.dp, height = 34.dp)
                .clip(RoundedCornerShape(2.dp))
                .background(courseColor(course.name))
        )
        Spacer(Modifier.width(10.dp))
        Column(Modifier.width(50.dp)) {
            Text(course.startTimeText, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = palette.ink)
            Text(course.endTimeText, fontSize = 11.sp, color = palette.secondary)
        }
        Spacer(Modifier.width(6.dp))
        Column(Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = course.name,
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Medium,
                    color = palette.ink,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
                if (course.adjustMark.isNotEmpty()) {
                    Spacer(Modifier.width(6.dp))
                    Tag(
                        text = if (course.adjustMark == "P") "部分调课" else "整体调课",
                        color = Color(0xFFE08A2E)
                    )
                }
            }
            Spacer(Modifier.height(3.dp))
            Text(
                text = listOfNotNull(
                    course.location.ifEmpty { null },
                    course.teacher.ifEmpty { null },
                    course.periodText
                ).joinToString("  "),
                fontSize = 11.sp,
                color = palette.secondary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

@Composable
fun EmptyHint(title: String, message: String) {
    val palette = LocalPalette.current
    Column(
        Modifier
            .fillMaxWidth()
            .padding(vertical = 30.dp, horizontal = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Box(
            Modifier
                .size(44.dp)
                .clip(CircleShape)
                .background(palette.accentSoft)
        )
        Spacer(Modifier.height(10.dp))
        Text(title, fontSize = 15.sp, fontWeight = FontWeight.Medium, color = palette.ink)
        Spacer(Modifier.height(4.dp))
        Text(message, fontSize = 12.sp, color = palette.secondary)
    }
}

@Composable
fun InfoRow(label: String, value: String) {
    val palette = LocalPalette.current
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
        Text(label, fontSize = 13.sp, color = palette.secondary, modifier = Modifier.width(48.dp))
        Text(value, fontSize = 14.sp, color = palette.ink, modifier = Modifier.weight(1f))
    }
}
