package com.gdsty.campus

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.temporal.ChronoUnit

/** 课表状态 + 本地缓存 + 周次换算。 */
class ScheduleStore(context: Context) {
    private val appContext = context.applicationContext

    var courses by mutableStateOf<List<Course>>(emptyList())
    var semesters by mutableStateOf<List<String>>(emptyList())
    var semester by mutableStateOf("")
    var currentWeek by mutableStateOf(1)
    var totalWeeks by mutableStateOf(22)
    var remark by mutableStateOf("")
    var lastUpdated by mutableStateOf<Long?>(null)
    var loading by mutableStateOf(false)
    var error by mutableStateOf<String?>(null)
    var profile by mutableStateOf<StudentProfile?>(null)

    /** 第 1 周的周一，默认 2026-08-31，每次刷新用教务的「第N周」标签校准。 */
    var weekOneMonday: LocalDate = LocalDate.of(2026, 8, 31)

    var onSessionExpired: (() -> Unit)? = null

    init {
        loadCache()
        recalculateWeek()
    }

    // MARK: - 周次

    fun recalculateWeek(now: LocalDate = LocalDate.now()) {
        val days = ChronoUnit.DAYS.between(weekOneMonday, mondayOf(now))
        val week = (days / 7).toInt() + 1
        currentWeek = week.coerceIn(1, maxOf(totalWeeks, 1))
    }

    fun weekOf(date: LocalDate): Int =
        (ChronoUnit.DAYS.between(weekOneMonday, mondayOf(date)) / 7).toInt() + 1

    fun dateFor(week: Int, weekday: Int): LocalDate =
        weekOneMonday.plusDays(((week - 1) * 7 + (weekday - 1)).toLong())

    fun coursesFor(week: Int, weekday: Int): List<Course> =
        courses.filter { it.weekday == weekday && it.matchesWeek(week) }
            .sortedBy { it.startMinutes }

    fun todayCourses(): List<Course> =
        coursesFor(currentWeek, LocalDate.now().dayOfWeek.value)

    // MARK: - 刷新

    suspend fun refresh() {
        if (loading) return
        loading = true
        error = null
        try {
            val result = JwClient.fetchTimetable(semester)
            courses = result.courses
            semesters = result.semesters
            if (result.selectedSemester.isNotEmpty()) semester = result.selectedSemester
            remark = result.remark
            JwClient.fetchCurrentWeek()?.let { week ->
                totalWeeks = week.second
                weekOneMonday = mondayOf(LocalDate.now()).minusWeeks((week.first - 1).toLong())
            }
            recalculateWeek()
            JwClient.fetchProfile()?.let { profile = it }
            lastUpdated = System.currentTimeMillis()
            saveCache()
            if (Prefs.bool("reminders.enabled", true)) {
                Reminders.ensureChannel(appContext)
                Reminders.reschedule(appContext, this)
            }
        } catch (e: JwException) {
            if (e.kind == JwException.Kind.SESSION_EXPIRED) onSessionExpired?.invoke()
            error = e.message
        } catch (e: Exception) {
            error = e.message ?: "刷新失败"
        } finally {
            loading = false
        }
    }

    suspend fun changeSemester(newSemester: String) {
        semester = newSemester
        refresh()
    }

    // MARK: - 缓存

    private fun saveCache() {
        val obj = JSONObject()
        obj.put("semester", semester)
        obj.put("currentWeek", currentWeek)
        obj.put("totalWeeks", totalWeeks)
        obj.put("remark", remark)
        obj.put("savedAt", lastUpdated ?: 0L)
        obj.put("weekOneMonday", weekOneMonday.toString())
        obj.put("semesters", JSONArray(semesters))
        val list = JSONArray()
        courses.forEach { course ->
            list.put(
                JSONObject()
                    .put("name", course.name)
                    .put("teacher", course.teacher)
                    .put("location", course.location)
                    .put("weekday", course.weekday)
                    .put("startPeriod", course.startPeriod)
                    .put("endPeriod", course.endPeriod)
                    .put("weeksText", course.weeksText)
                    .put("weeks", JSONArray(course.weeks))
                    .put("adjustMark", course.adjustMark)
            )
        }
        obj.put("courses", list)
        profile?.let { p ->
            obj.put(
                "profile",
                JSONObject()
                    .put("name", p.name)
                    .put("studentID", p.studentID)
                    .put("college", p.college)
                    .put("major", p.major)
                    .put("className", p.className)
                    .put("grade", p.grade)
                    .put("gender", p.gender)
            )
        }
        Prefs.put("cache.timetable", obj.toString())
    }

    private fun loadCache() {
        val raw = Prefs.string("cache.timetable")
        if (raw.isEmpty()) return
        runCatching {
            val obj = JSONObject(raw)
            semester = obj.optString("semester")
            totalWeeks = obj.optInt("totalWeeks", 22)
            currentWeek = obj.optInt("currentWeek", 1)
            remark = obj.optString("remark")
            val savedAt = obj.optLong("savedAt", 0L)
            if (savedAt > 0) lastUpdated = savedAt
            obj.optString("weekOneMonday").takeIf { it.isNotEmpty() }?.let {
                weekOneMonday = LocalDate.parse(it)
            }
            val semList = obj.optJSONArray("semesters")
            if (semList != null) {
                semesters = (0 until semList.length()).map { semList.optString(it) }
            }
            val list = obj.optJSONArray("courses")
            if (list != null) {
                courses = (0 until list.length()).mapNotNull { index ->
                    val item = list.optJSONObject(index) ?: return@mapNotNull null
                    val weeksArray = item.optJSONArray("weeks")
                    val weeks = if (weeksArray == null) emptyList() else
                        (0 until weeksArray.length()).map { weeksArray.optInt(it) }
                    Course(
                        name = item.optString("name"),
                        teacher = item.optString("teacher"),
                        location = item.optString("location"),
                        weekday = item.optInt("weekday", 1),
                        startPeriod = item.optInt("startPeriod", 1),
                        endPeriod = item.optInt("endPeriod", 2),
                        weeksText = item.optString("weeksText"),
                        weeks = weeks,
                        adjustMark = item.optString("adjustMark")
                    )
                }
            }
            obj.optJSONObject("profile")?.let { p ->
                profile = StudentProfile(
                    name = p.optString("name"),
                    studentID = p.optString("studentID"),
                    college = p.optString("college"),
                    major = p.optString("major"),
                    className = p.optString("className"),
                    grade = p.optString("grade"),
                    gender = p.optString("gender")
                )
            }
        }
    }

    companion object {
        fun mondayOf(date: LocalDate): LocalDate =
            date.minusDays((date.dayOfWeek.value - 1).toLong())
    }
}
