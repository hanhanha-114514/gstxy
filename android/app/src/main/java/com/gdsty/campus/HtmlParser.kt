package com.gdsty.campus

import kotlin.math.abs

/**
 * 只用正则 / 字符串处理解析教务系统页面。
 * 学校用的是经典「强智」系统，页面全部是服务端渲染的 HTML 表格。
 */
object HtmlParser {

    private fun rx(pattern: String) =
        Regex(pattern, setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL))

    /** 返回每次匹配的分组列表（第 0 项是整段匹配）。 */
    fun matches(pattern: String, text: String): List<List<String>> {
        val regex = runCatching { rx(pattern) }.getOrNull() ?: return emptyList()
        return regex.findAll(text).map { it.groupValues.toList() }.toList()
    }

    fun stripTags(html: String): String {
        var s = html
        s = s.replace(Regex("<br\\s*/?>", RegexOption.IGNORE_CASE), "\n")
        s = s.replace(Regex("</(p|div|tr|li)>", RegexOption.IGNORE_CASE), "\n")
        s = s.replace(Regex("<[^>]+>"), "")
        return decodeEntities(s)
    }

    fun decodeEntities(s: String): String {
        var out = s
        val table = listOf(
            "&nbsp;" to " ", "&amp;" to "&", "&lt;" to "<", "&gt;" to ">",
            "&quot;" to "\"", "&#39;" to "'", "&apos;" to "'"
        )
        for ((k, v) in table) out = out.replace(k, v)
        return out
    }

    fun cleanLines(text: String): List<String> =
        text.split("\n")
            .map { it.replace('\u00A0', ' ').replace("&nbsp;", " ").trim() }
            .filter { it.isNotEmpty() }

    fun isLoginOrErrorPage(html: String): Boolean =
        html.contains("非法访问") || html.contains("非法登录") ||
            html.contains("请输入您的账号") || html.contains("请输入验证码")

    // MARK: - 课表

    fun parseTimetable(html: String): TimetableResult {
        // 只删掉简化的 kbcontent1 div，保留带详情的 kbcontent。
        val cleaned = html.replace(
            Regex(
                "(?s)<div[^>]*class\\s*=\\s*[\"']?kbcontent1[^>]*>.*?</div>",
                setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)
            ),
            ""
        )
        val result = parseTimetableVariant(cleaned)
        if (result.courses.any { it.name.trim().isNotEmpty() }) return result
        return parseTimetableVariant(html)
    }

    private val weekdayTokens = listOf(
        "星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"
    )

    private fun parseTimetableVariant(html: String): TimetableResult {
        val semesters = mutableListOf<String>()
        var selected = ""
        for (m in matches("<option[^>]*value=\"([0-9]{4}-[0-9]{4}-[0-9])\"([^>]*)>", html)) {
            if (!semesters.contains(m[1])) semesters.add(m[1])
            if (m[2].contains("selected")) selected = m[1]
        }
        if (selected.isEmpty()) selected = semesters.firstOrNull() ?: ""

        val courses = mutableListOf<Course>()
        val seen = mutableSetOf<String>()
        var remark = ""
        var weekdayColumns = listOf<Pair<Int, Int>>() // weekday -> cell index
        var dataRowIndex = 0

        for (row in matches("<tr[^>]*>(.*?)</tr>", html)) {
            val cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", row[1]).map { it[1] }
            if (cells.size < 2) continue
            val cellTexts = cells.map { stripTags(it).trim() }

            val hasWeekdayHeader = cellTexts.drop(1).any { text ->
                weekdayTokens.any { text.contains(it) }
            }
            if (hasWeekdayHeader) {
                val mapping = mutableListOf<Pair<Int, Int>>()
                cellTexts.forEachIndexed { index, text ->
                    val offset = weekdayTokens.indexOfFirst { text.contains(it) }
                    if (offset >= 0) mapping.add((offset + 1) to index)
                }
                if (mapping.size >= 2) weekdayColumns = mapping
                continue
            }
            if (cellTexts[0].contains("备注") || cellTexts[0].contains("说明")) {
                remark = cleanLines(stripTags(row[1])).joinToString(" ")
                continue
            }
            if (cellTexts.drop(1).none { it.isNotEmpty() }) continue

            dataRowIndex += 1
            val rowRange = rowPeriodRange(cells[0], dataRowIndex)

            val columns = if (weekdayColumns.isEmpty()) (1..7).map { it to it } else weekdayColumns
            for ((weekday, index) in columns) {
                if (index >= cells.size) continue
                val cellHTML = cells[index]
                if (stripTags(cellHTML).trim().isEmpty()) continue
                for (chunk in splitCourseChunks(cellHTML)) {
                    val course = parseCourseChunk(
                        chunk, weekday, rowRange.first, rowRange.last
                    ) ?: continue
                    val name = course.name.trim()
                    if (name.isEmpty()) continue
                    if (seen.add(course.id)) courses.add(course.copy(name = name))
                }
            }
        }

        courses.sortWith(
            compareBy({ it.weekday }, { it.startPeriod }, { it.name })
        )
        return TimetableResult(courses, semesters, selected, remark)
    }

    /** 一个格子里多门课之间用虚线段隔开。 */
    fun splitCourseChunks(cellHTML: String): List<String> {
        val regex = runCatching { Regex("[-—–]{3,}") }.getOrNull() ?: return listOf(cellHTML)
        val chunks = mutableListOf<String>()
        var cursor = 0
        for (match in regex.findAll(cellHTML)) {
            chunks.add(cellHTML.substring(cursor, match.range.first))
            cursor = match.range.last + 1
        }
        chunks.add(cellHTML.substring(cursor))
        return chunks
    }

    /**
     * 行对应的节次范围，来自最左侧的节次列。
     * 页面变体有 "1-2节 08:30-09:50"、"第一大节 / 08:30-09:50" 或只有时间，
     * 因此依次尝试多种兜底。
     */
    fun rowPeriodRange(cellHTML: String, fallbackIndex: Int): IntRange {
        val text = stripTags(cellHTML)
        val withoutClock = text.replace(Regex("[0-9]{1,2}\\s*[:：]\\s*[0-9]{2}"), " ")
        val numbers = periodNumbers(withoutClock)
        if (numbers.isNotEmpty()) {
            val first = numbers.first()
            val last = numbers.last()
            return minOf(first, last)..maxOf(first, last)
        }
        val cn = matches("第\\s*([一二三四五六七八九十]+)\\s*大节", text).firstOrNull()
        if (cn != null) {
            val ordinal = chineseNumber(cn[1])
            if (ordinal != null && ordinal in 1..7) return (2 * ordinal - 1)..(2 * ordinal)
        }
        val clockMatch = matches("([0-9]{1,2})\\s*[:：]\\s*([0-9]{2})", text).firstOrNull()
        if (clockMatch != null) {
            val hour = clockMatch[1].toIntOrNull()
            val minute = clockMatch[2].toIntOrNull()
            if (hour != null && minute != null) {
                val clock = hour * 60 + minute
                val nearest = (1..12).minByOrNull { abs(PeriodClock.start(it) - clock) } ?: 1
                return nearest..nearest
            }
        }
        val start = (2 * fallbackIndex - 1).coerceIn(1, 12)
        return start..minOf(start + 1, 14)
    }

    /** 一…十二 转整数。 */
    fun chineseNumber(text: String): Int? {
        val digits = mapOf(
            '一' to 1, '二' to 2, '三' to 3, '四' to 4, '五' to 5,
            '六' to 6, '七' to 7, '八' to 8, '九' to 9
        )
        val chars = text.toCharArray()
        if (chars.isEmpty()) return null
        if (chars.size == 1) {
            if (chars[0] == '十') return 10
            return digits[chars[0]]
        }
        if (chars.size == 2) {
            if (chars[0] == '十') {
                val unit = digits[chars[1]]
                if (unit != null) return 10 + unit
            }
            if (chars[1] == '十') {
                val ten = digits[chars[0]]
                if (ten != null) return ten * 10
            }
        }
        return null
    }

    /** title="老师" 元素里的文本，引号可能是单引号也可能是双引号。 */
    fun titled(title: String, chunk: String): String {
        val escaped = Regex.escape(title)
        val pattern = "<[^>]*title\\s*=\\s*[\"']$escaped[\"'][^>]*>(.*?)</[^>]+>"
        for (m in matches(pattern, chunk)) {
            val text = cleanLines(stripTags(m[1])).joinToString(" ")
            if (text.isNotEmpty()) return text
        }
        return ""
    }

    private fun parseCourseChunk(
        chunk: String, weekday: Int, rowStart: Int, rowEnd: Int
    ): Course? {
        var titledTeacher = titled("老师", chunk)
        if (titledTeacher.isEmpty()) titledTeacher = titled("教师", chunk)
        val titledWeeks = titled("周次(节次)", chunk)
        val titledLocation = titled("教室", chunk)

        var lines = cleanLines(stripTags(chunk))
        // 页面把每格内容重复渲染两遍（一显一隐），只保留前半。
        if (lines.size >= 2 && lines.size % 2 == 0) {
            val half = lines.size / 2
            if (lines.take(half) == lines.takeLast(half)) lines = lines.take(half)
        }
        val first = lines.firstOrNull()
        if (first.isNullOrEmpty()) return null

        var name = first
        if (name.contains("[") || Regex("^[0-9]").containsMatchIn(name) ||
            !Regex("[\\u4e00-\\u9fa5A-Za-z]").containsMatchIn(name)
        ) {
            name = lines.maxByOrNull { it.length } ?: name
        }
        var mark = ""
        if (name.endsWith(" P") || name.endsWith(" O")) {
            mark = name.takeLast(1)
            name = name.dropLast(2).trim()
        } else if (name.endsWith("P") || name.endsWith("O")) {
            val base = name.dropLast(1)
            if (base.isNotEmpty()) {
                mark = name.takeLast(1)
                name = base
            }
        }

        var teacher = ""
        var location = ""
        var weeksText = ""
        var weeks = listOf<Int>()
        var startPeriod = rowStart
        var endPeriod = rowEnd

        for (line in lines.drop(1)) {
            if (line.contains("周") && (line.contains("[") || line.contains("节"))) {
                weeksText = line
                weeks = parseWeeks(line)
                val periods = periodNumbers(bracketPart(line))
                if (periods.isNotEmpty()) {
                    startPeriod = periods.first()
                    endPeriod = periods.last()
                }
            } else if (teacher.isEmpty()) {
                teacher = line
            } else if (location.isEmpty()) {
                location = line
            }
        }

        if (titledTeacher.isNotEmpty()) teacher = titledTeacher
        if (titledLocation.isNotEmpty()) location = titledLocation
        if (titledWeeks.isNotEmpty()) {
            weeksText = titledWeeks
            weeks = parseWeeks(titledWeeks)
            val periods = periodNumbers(bracketPart(titledWeeks))
            if (periods.isNotEmpty()) {
                startPeriod = periods.first()
                endPeriod = periods.last()
            }
        }
        // 课程名是 title="老师" 元素前面的那段文字。
        if (titledTeacher.isNotEmpty()) {
            val index = chunk.indexOf("title=\"老师\"").takeIf { it >= 0 }
                ?: chunk.indexOf("title='老师'").takeIf { it >= 0 }
                ?: chunk.indexOf("title=\"教师\"").takeIf { it >= 0 }
                ?: chunk.indexOf("title='教师'").takeIf { it >= 0 }
            if (index != null && index > 0) {
                var prefix = chunk.substring(0, index)
                val tagStart = prefix.lastIndexOf('<')
                if (tagStart >= 0) prefix = prefix.substring(0, tagStart)
                val candidate = cleanLines(stripTags(prefix)).lastOrNull()
                if (candidate != null && candidate.isNotEmpty() && candidate != titledTeacher &&
                    Regex("[\\u4e00-\\u9fa5A-Za-z]").containsMatchIn(candidate)
                ) {
                    name = candidate
                }
            }
        }
        if (name.trim().isEmpty()) {
            val idx = lines.indexOf(teacher)
            if (idx > 0) name = lines[idx - 1]
        }

        return Course(
            name = name,
            teacher = teacher,
            location = location,
            weekday = weekday,
            startPeriod = startPeriod,
            endPeriod = endPeriod,
            weeksText = weeksText,
            weeks = weeks,
            adjustMark = mark
        )
    }

    private fun bracketPart(line: String): String {
        val open = line.indexOf('[')
        val close = line.indexOf(']')
        if (open < 0 || close < 0 || open >= close) return ""
        return line.substring(open + 1, close)
    }

    /** "1、2节" / "01-02-03-04" / "7-10节" → 节次列表。 */
    fun periodNumbers(text: String): List<Int> =
        matches("([0-9]{1,2})", text).mapNotNull { it[1].toIntOrNull() }
            .filter { it in 1..14 }

    /** "7-18(周)" / "4,7-18周" / "7-8,10-14,16-17(周)" → 展开后的周次列表。 */
    fun parseWeeks(text: String): List<Int> {
        var spec = text
        val paren = spec.indexOf('(')
        if (paren >= 0) spec = spec.substring(0, paren)
        val bracket = spec.indexOf('[')
        if (bracket >= 0) spec = spec.substring(0, bracket)
        spec = spec.replace("周", "")
        val result = mutableListOf<Int>()
        for (part in spec.split(",")) {
            val p = part.trim()
            if (p.contains("-")) {
                val bounds = p.split("-").mapNotNull { it.trim().toIntOrNull() }
                if (bounds.size == 2 && bounds[0] <= bounds[1] && bounds[1] <= 40) {
                    for (w in bounds[0]..bounds[1]) result.add(w)
                }
            } else {
                val n = p.toIntOrNull()
                if (n != null && n in 1..40) result.add(n)
            }
        }
        return result.toSortedSet().toList()
    }

    // MARK: - 当前周

    /** 个人信息页会显示「第17周/22周」这样的进度标签。 */
    fun parseCurrentWeek(html: String): Pair<Int, Int>? {
        val text = stripTags(html)
        for (m in matches("第\\s*([0-9]{1,2})\\s*周\\s*/\\s*([0-9]{1,2})\\s*周", text)) {
            val c = m[1].toIntOrNull()
            val t = m[2].toIntOrNull()
            if (c != null && t != null && c >= 1 && t >= c) return c to t
        }
        for (m in matches("学期第\\s*([0-9]{1,2})\\s*周", text)) {
            val c = m[1].toIntOrNull()
            if (c != null && c >= 1) return c to 22
        }
        return null
    }

    // MARK: - 个人信息

    /**
     * 个人信息页有多个「标签 / 值」表格，家庭成员表里也有「姓名」列（值是「与本人的关系」）。
     * 因此逐表扫描，取含学号的那张表。
     */
    fun parseProfile(html: String): StudentProfile? {
        val labels = setOf(
            "姓名", "学号", "性别", "年级", "院系", "学院", "系部", "专业", "班级", "行政班"
        )

        fun normalised(text: String) = text
            .replace("：", "").replace(":", "")
            .replace('\u00A0', ' ').trim()

        fun isLabel(text: String) = labels.contains(normalised(text))
        fun isUsable(text: String): Boolean {
            val value = normalised(text)
            return value.isNotEmpty() && !isLabel(value) &&
                !value.contains("关系") && !value.contains("本人")
        }

        val tables = matches("(?s)<table[^>]*>(.*?)</table>", html).map { it[1] }
        val scopes = if (tables.isEmpty()) listOf(html) else tables

        var best = mapOf<String, String>()
        for (scope in scopes) {
            val fields = mutableMapOf<String, String>()
            for (row in matches("<tr[^>]*>(.*?)</tr>", scope)) {
                val cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", row[1])
                    .map { cleanLines(stripTags(it[1])).joinToString(" ") }
                if (cells.size < 2) continue
                if (cells.count { isLabel(it) } >= 2) continue
                for (index in 0 until cells.size - 1) {
                    val key = normalised(cells[index])
                    if (!labels.contains(key)) continue
                    if (!isUsable(cells[index + 1])) continue
                    if (!fields.containsKey(key)) fields[key] = normalised(cells[index + 1])
                }
            }
            // 学生本人的那张表一定有学号，家庭成员表没有。
            if (fields["学号"] != null && fields["姓名"] != null) {
                best = fields
                break
            }
            if (best.isEmpty() && fields["姓名"] != null) best = fields
        }

        // 兜底：页面把「姓名：张三」写成正文。
        if (best.isEmpty()) {
            val text = stripTags(html)
            for (label in labels) {
                for (m in matches(label + "[：:]\\s*([^\\s<>]{1,20})", text)) {
                    if (isUsable(m[1])) {
                        best = best + (label to normalised(m[1]))
                        break
                    }
                }
            }
        }

        val name = best["姓名"] ?: ""
        // 真实姓名是 2-6 个汉字，且不含空格。
        val validName = Regex("^[\\u4e00-\\u9fa5]{2,6}$").matches(name)
        val profile = StudentProfile(
            name = if (validName) name else "",
            studentID = best["学号"] ?: "",
            college = best["学院"] ?: best["院系"] ?: best["系部"] ?: "",
            major = best["专业"] ?: "",
            className = best["班级"] ?: best["行政班"] ?: "",
            grade = best["年级"] ?: "",
            gender = best["性别"] ?: ""
        )
        return if (profile.isEmpty) null else profile
    }

    // MARK: - 成绩

    /** 框架页里的 iframe src（成绩列表放在 iframe 里）。 */
    fun iframeSource(html: String): String? {
        for (m in matches("<iframe[^>]*src=\"([^\"]+)\"", html)) {
            val src = decodeEntities(m[1])
            if (src.isNotEmpty()) return src
        }
        return null
    }

    /** 按表头列名匹配解析成绩表。 */
    fun parseGrades(html: String): List<GradeItem> {
        var headerIndex = mapOf<String, Int>()
        val items = mutableListOf<GradeItem>()

        for (row in matches("<tr[^>]*>(.*?)</tr>", html)) {
            val cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", row[1])
                .map { cleanLines(stripTags(it[1])).joinToString(" ") }
            if (cells.size < 4) continue

            if (cells.any { it.contains("课程名称") }) {
                headerIndex = mutableMapOf<String, Int>().also { map ->
                    cells.forEachIndexed { i, c -> map[c] = i }
                }
                continue
            }
            val nameIdx = headerIndex.entries.firstOrNull { it.key.contains("课程名称") }?.value
            if (nameIdx == null || nameIdx >= cells.size || cells[nameIdx].isEmpty()) continue

            fun value(keywords: List<String>): String {
                for ((key, idx) in headerIndex) {
                    if (keywords.any { key.contains(it) } && idx < cells.size) return cells[idx]
                }
                return ""
            }

            items.add(
                GradeItem(
                    semester = value(listOf("开课学期", "学年学期")),
                    courseName = cells[nameIdx],
                    score = value(listOf("总评成绩", "成绩")),
                    credit = value(listOf("学分")),
                    courseNature = value(listOf("课程性质", "课程属性"))
                )
            )
        }
        return items
    }
}
