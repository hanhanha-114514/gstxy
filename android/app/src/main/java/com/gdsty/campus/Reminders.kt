package com.gdsty.campus

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import java.time.LocalDate
import java.time.ZoneId

/** 课前本地提醒：用 AlarmManager 排未来 14 天的闹钟，课程变了就重排。 */
object Reminders {
    const val CHANNEL_ID = "class-reminder"
    private const val IDS_KEY = "reminder.ids"

    fun ensureChannel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(CHANNEL_ID, "上课提醒", NotificationManager.IMPORTANCE_DEFAULT)
        channel.description = "课前提醒，按课表自动安排"
        manager.createNotificationChannel(channel)
    }

    fun enabled(): Boolean = Prefs.bool("reminders.enabled", true)

    fun leadMinutes(): Int {
        val value = Prefs.int("reminders.leadMinutes", 30)
        return if (value <= 0) 30 else value
    }

    private fun intentFor(context: Context, id: Int, title: String, body: String): Intent =
        Intent(context, ClassAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
        }

    fun reschedule(context: Context, store: ScheduleStore) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        cancelAll(context, alarmManager)
        if (!enabled()) return
        ensureChannel(context)

        val now = System.currentTimeMillis()
        val lead = leadMinutes() * 60_000L
        val ids = mutableListOf<Int>()
        var dayOffset = 0
        while (dayOffset < 14) {
            if (ids.size >= 60) break
            val day = LocalDate.now().plusDays(dayOffset.toLong())
            val week = store.weekOf(day)
            if (week in 1..store.totalWeeks) {
                for (course in store.coursesFor(week, day.dayOfWeek.value)) {
                    if (ids.size >= 60) break
                    val startMillis = day.atStartOfDay(ZoneId.systemDefault())
                        .toInstant().toEpochMilli() + course.startMinutes * 60_000L
                    val fire = startMillis - lead
                    if (fire <= now) continue
                    val title = "${leadMinutes()} 分钟后上课"
                    val body = course.name + " " + course.timeRangeText +
                        if (course.location.isEmpty()) "" else " · " + course.location
                    val requestCode = ("c" + course.id + week + day).hashCode()
                    val pending = PendingIntent.getBroadcast(
                        context,
                        requestCode,
                        intentFor(context, requestCode, title, body),
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fire, pending)
                    ids.add(requestCode)
                }
            }
            dayOffset += 1
        }
        Prefs.put(IDS_KEY, ids.joinToString(","))
    }

    private fun cancelAll(context: Context, alarmManager: AlarmManager) {
        Prefs.string(IDS_KEY).split(",")
            .mapNotNull { it.trim().toIntOrNull() }
            .forEach { id ->
                val pending = PendingIntent.getBroadcast(
                    context,
                    id,
                    Intent(context, ClassAlarmReceiver::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                alarmManager.cancel(pending)
                pending.cancel()
            }
        Prefs.put(IDS_KEY, "")
    }
}
