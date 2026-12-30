package com.gdsty.campus

/** 一节课。weekday：1 = 周一 … 7 = 周日。 */
data class Course(
    val name: String,
    val teacher: String,
    val location: String,
    val weekday: Int,
    val startPeriod: Int,
    val endPeriod: Int,
    val weeksText: String,
    val weeks: List<Int>,
    /** "P" = 部分调课，"O" = 整体调课，"" = 无。 */
    val adjustMark: String
) {
    val id: String
        get() = "$name|$weekday|$startPeriod-$endPeriod|$weeksText|$teacher|$location"

    val startMinutes: Int get() = PeriodClock.start(startPeriod)
    val endMinutes: Int get() = PeriodClock.end(endPeriod)
    val startTimeText: String get() = PeriodClock.text(startMinutes)
    val endTimeText: String get() = PeriodClock.text(endMinutes)
    val timeRangeText: String get() = "$startTimeText-$endTimeText"
    val periodText: String
        get() = if (startPeriod == endPeriod) "第${startPeriod}节" else "第${startPeriod}-${endPeriod}节"

    fun matchesWeek(week: Int): Boolean = weeks.isEmpty() || weeks.contains(week)
}

/** 学校 2026 级作息时间表：上午 1-4 节 08:30-11:20，中午 12:20-13:50，
 *  下午 5-8 节 14:10-17:30，晚上 9-12 节 18:30-21:40。 */
object PeriodClock {
    private val starts = mapOf(
        1 to 510, 2 to 550, 3 to 600, 4 to 640,
        5 to 850, 6 to 900, 7 to 960, 8 to 1010,
        9 to 1110, 10 to 1160, 11 to 1210, 12 to 1260,
        13 to 740, 14 to 790
    )
    private val ends = mapOf(
        1 to 550, 2 to 590, 3 to 640, 4 to 680,
        5 to 890, 6 to 940, 7 to 1000, 8 to 1050,
        9 to 1150, 10 to 1200, 11 to 1250, 12 to 1300,
        13 to 780, 14 to 830
    )

    fun start(period: Int): Int = starts[period] ?: 500
    fun end(period: Int): Int = ends[period] ?: 580

    fun text(minutes: Int): String = "%02d:%02d".format(minutes / 60, minutes % 60)
}

data class StudentProfile(
    val name: String = "",
    val studentID: String = "",
    val college: String = "",
    val major: String = "",
    val className: String = "",
    val grade: String = "",
    val gender: String = ""
) {
    val isEmpty: Boolean
        get() = name.isEmpty() && studentID.isEmpty() && college.isEmpty() &&
            major.isEmpty() && className.isEmpty()
}

data class GradeItem(
    val semester: String,
    val courseName: String,
    val score: String,
    val credit: String,
    val courseNature: String
) {
    val id: String get() = "$semester|$courseName|$score"
}

data class TimetableResult(
    val courses: List<Course>,
    val semesters: List<String>,
    val selectedSemester: String,
    val remark: String
)

class JwException(val kind: Kind, message: String) : Exception(message) {
    enum class Kind { SESSION_EXPIRED, NETWORK, PARSE }
}
