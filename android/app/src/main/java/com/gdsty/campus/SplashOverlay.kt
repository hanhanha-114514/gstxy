package com.gdsty.campus

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** 冷启动开屏：流动渐变 + 应用图标 + by Hanhanha，约 1.8 秒后淡出。 */
@Composable
fun SplashOverlay(onFinish: () -> Unit) {
    val transition = rememberInfiniteTransition(label = "splash")
    val shift by transition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 5200, easing = LinearEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "shift"
    )

    val brush = Brush.linearGradient(
        colors = listOf(
            Color(0xFF35608F),
            Color(0xFF4E6C99),
            Color(0xFF3F7A5E),
            Color(0xFF5E8BC0)
        ),
        start = Offset(shift * 780f - 200f, 0f),
        end = Offset(shift * 780f + 700f, 1400f)
    )

    val iconScale = remember { Animatable(0.72f) }
    val iconAlpha = remember { Animatable(0f) }
    val byAlpha = remember { Animatable(0f) }
    val fade = remember { Animatable(1f) }

    LaunchedEffect(Unit) {
        launch {
            iconScale.animateTo(
                targetValue = 1f,
                animationSpec = spring(
                    dampingRatio = 0.66f,
                    stiffness = Spring.StiffnessLow
                )
            )
        }
        launch { iconAlpha.animateTo(1f, tween(420)) }
        delay(240)
        byAlpha.animateTo(1f, tween(420))
        delay(1180)
        fade.animateTo(0f, tween(460))
        onFinish()
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(brush)
            .alpha(fade.value),
        contentAlignment = Alignment.Center
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Image(
                painter = painterResource(R.drawable.app_icon),
                contentDescription = null,
                modifier = Modifier
                    .size(88.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .graphicsLayer {
                        scaleX = iconScale.value
                        scaleY = iconScale.value
                        alpha = iconAlpha.value
                    }
            )
            Spacer(Modifier.height(20.dp))
            Text(
                text = "by Hanhanha",
                fontSize = 14.sp,
                fontWeight = FontWeight.Medium,
                letterSpacing = 2.sp,
                color = Color.White.copy(alpha = 0.93f),
                modifier = Modifier.alpha(byAlpha.value)
            )
        }
    }
}
