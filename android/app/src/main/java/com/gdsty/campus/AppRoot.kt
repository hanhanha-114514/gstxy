package com.gdsty.campus

import android.app.Activity
import android.content.res.Configuration
import android.graphics.drawable.ColorDrawable
import androidx.activity.ComponentActivity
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import kotlinx.coroutines.launch

@Composable
fun CampusApp(activity: ComponentActivity) {
    val appearance = remember { mutableStateOf(Prefs.string("appearance.mode", "system")) }
    val loggedIn = remember { mutableStateOf(Prefs.bool("jw.loggedIn", false)) }
    val store = remember { ScheduleStore(activity.applicationContext) }
    val engine = remember { LoginEngine(activity) }
    val scope = rememberCoroutineScope()
    var showSplash by remember { mutableStateOf(true) }

    LaunchedEffect(appearance.value) { applyWindowStyle(activity, appearance.value) }

    LaunchedEffect(Unit) {
        store.onSessionExpired = {
            loggedIn.value = false
            Prefs.put("jw.loggedIn", false)
        }
    }

    CampusTheme(appearance.value) {
        Surface(modifier = Modifier.fillMaxSize(), color = LocalPalette.current.bg) {
            Box(Modifier.fillMaxSize()) {
                if (loggedIn.value) {
                    MainTabs(
                        store = store,
                        appearance = appearance.value,
                        onAppearanceChange = { mode ->
                            appearance.value = mode
                            Prefs.put("appearance.mode", mode)
                        },
                        onLogout = {
                            loggedIn.value = false
                        }
                    )
                } else {
                    LoginScreen(engine) {
                        loggedIn.value = true
                        scope.launch { store.refresh() }
                    }
                }
                if (showSplash) {
                    SplashOverlay { showSplash = false }
                }
            }
        }
    }
}

@Composable
private fun MainTabs(
    store: ScheduleStore,
    appearance: String,
    onAppearanceChange: (String) -> Unit,
    onLogout: () -> Unit
) {
    var tab by rememberSaveable { mutableStateOf(0) }
    val scope = rememberCoroutineScope()

    LaunchedEffect(Unit) {
        if (store.courses.isEmpty()) store.refresh()
    }

    Column(
        Modifier
            .fillMaxSize()
            .statusBarsPadding()
    ) {
        Box(
            Modifier
                .weight(1f)
                .fillMaxWidth()
        ) {
            when (tab) {
                0 -> TodayScreen(store) { scope.launch { store.refresh() } }
                1 -> WeekScreen(store)
                2 -> GradesScreen()
                3 -> LifeScreen()
                else -> ProfileScreen(
                    store = store,
                    appearanceMode = appearance,
                    onAppearanceChange = onAppearanceChange,
                    onRefresh = { scope.launch { store.refresh() } },
                    onLogout = onLogout
                )
            }
        }
        BottomBar(tab) { tab = it }
    }
}

@Composable
private fun BottomBar(selected: Int, onSelect: (Int) -> Unit) {
    val palette = LocalPalette.current
    val labels = listOf("今日", "课程", "成绩", "生活", "我的")
    Column(Modifier.fillMaxWidth().background(palette.card)) {
        Box(
            Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(palette.hairline)
        )
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(vertical = 8.dp),
            horizontalArrangement = Arrangement.SpaceEvenly,
            verticalAlignment = Alignment.CenterVertically
        ) {
            labels.forEachIndexed { index, label ->
                val active = index == selected
                Column(
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(12.dp))
                        .clickable { onSelect(index) }
                        .padding(vertical = 4.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        label,
                        fontSize = 13.sp,
                        fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
                        color = if (active) palette.accent else palette.secondary
                    )
                    Spacer(Modifier.height(4.dp))
                    Box(
                        Modifier
                            .size(width = 14.dp, height = 3.dp)
                            .clip(RoundedCornerShape(2.dp))
                            .background(if (active) palette.accent else Color.Transparent)
                    )
                }
            }
        }
    }
}

private fun applyWindowStyle(activity: Activity, mode: String) {
    val systemDark = (activity.resources.configuration.uiMode and
        Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    val dark = when (mode) {
        "dark" -> true
        "light" -> false
        else -> systemDark
    }
    activity.window.setBackgroundDrawable(
        ColorDrawable(if (dark) 0xFF12141A.toInt() else 0xFFF4F6F8.toInt())
    )
    val controller = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
    controller.isAppearanceLightStatusBars = !dark
    controller.isAppearanceLightNavigationBars = !dark
}
