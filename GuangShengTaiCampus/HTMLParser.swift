import Foundation

/// Conservative HTML parsing with regex / string handling only.
/// The portal is a classic 强智 (Qiangzhi) system: server-rendered HTML tables.
enum HTMLParser {

    // MARK: - Generic helpers

    static func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            (0..<match.numberOfRanges).map { i in
                let r = match.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
        }
    }

    static func stripTags(_ html: String) -> String {
        var s = html
        s = s.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "</(p|div|tr|li)>", with: "\n", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        s = decodeEntities(s)
        return s
    }

    static func decodeEntities(_ s: String) -> String {
        var out = s
        let table = [
            "&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">",
            "&quot;": "\"", "&#39;": "'", "&apos;": "'"
        ]
        for (k, v) in table { out = out.replacingOccurrences(of: k, with: v) }
        return out
    }

    static func cleanLines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
            .map { $0.replacingOccurrences(of: "\u{00A0}", with: " ")
                     .replacingOccurrences(of: "&nbsp;", with: " ")
                     .trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    static func isLoginOrErrorPage(_ html: String) -> Bool {
        html.contains("非法访问") || html.contains("非法登录")
            || html.contains("请输入您的账号") || html.contains("请输入验证码")
    }

    // MARK: - Timetable

    /// Parse /jsxsd/xskb/xskb_list.do HTML.
    /// Rows are period blocks, columns Monday...Sunday. A cell holds one or
    /// more courses separated by a dashed line; each course block is lines:
    /// name / teacher / weeks[periods] / location. Cross-period courses are
    /// repeated in adjacent rows and must be deduplicated.
    static func parseTimetable(_ html: String) -> TimetableResult {
        // Android-tested logic: remove only the simple kbcontent1 div,
        // keep the detailed kbcontent div, parse once.
        let cleaned = html.replacingOccurrences(
            of: "(?s)<div[^>]*class\\s*=\\s*[\"']?kbcontent1[^>]*>.*?</div>",
            with: "", options: [.regularExpression, .caseInsensitive]
        )
        let result = parseTimetableVariant(cleaned)
        if result.courses.contains(where: { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }) {
            return result
        }
        return parseTimetableVariant(html)
    }

    /// Header tokens of the grid table, in Monday...Sunday order.
    private static let weekdayTokens = [
        "星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"
    ]

    private static func parseTimetableVariant(_ html: String) -> TimetableResult {
        // Semester options: <option value="2026-2027-1" selected>
        var semesters: [String] = []
        var selected = ""
        for m in matches("<option[^>]*value=\"([0-9]{4}-[0-9]{4}-[0-9])\"([^>]*)>", in: html) {
            if !semesters.contains(m[1]) { semesters.append(m[1]) }
            if m[2].contains("selected") { selected = m[1] }
        }
        if selected.isEmpty { selected = semesters.first ?? "" }

        var courses: [Course] = []
        var seen = Set<String>()
        var remark = ""
        // Cell index -> weekday, taken from the 星期一...星期日 header row.
        var weekdayColumns: [(weekday: Int, index: Int)] = []
        var dataRowIndex = 0

        let rows = matches("<tr[^>]*>(.*?)</tr>", in: html)
        for row in rows {
            let cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", in: row[1]).map { $0[1] }
            guard cells.count >= 2 else { continue }
            let cellTexts = cells.map {
                stripTags($0).trimmingCharacters(in: .whitespacesAndNewlines)
            }

            // Header row: which column holds which weekday.
            let hasWeekdayHeader = cellTexts.dropFirst().contains { text in
                weekdayTokens.contains { text.contains($0) }
            }
            if hasWeekdayHeader {
                var mapping: [(weekday: Int, index: Int)] = []
                for (index, text) in cellTexts.enumerated() {
                    for (offset, token) in weekdayTokens.enumerated() where text.contains(token) {
                        mapping.append((weekday: offset + 1, index: index))
                        break
                    }
                }
                if mapping.count >= 2 { weekdayColumns = mapping }
                continue
            }
            if cellTexts[0].contains("备注") || cellTexts[0].contains("说明") {
                remark = cleanLines(stripTags(row[1])).joined(separator: " ")
                continue
            }
            // Skip rows without any course content (spacers, footers).
            guard cellTexts.dropFirst().contains(where: { !$0.isEmpty }) else { continue }

            dataRowIndex += 1
            let rowRange = rowPeriodRange(from: cells[0], fallbackIndex: dataRowIndex)

            // Columns follow the header when it was found, else assume
            // cell 0 is 节次 and cells 1...7 are Monday...Sunday.
            let columns: [(weekday: Int, index: Int)] = weekdayColumns.isEmpty
                ? (1...7).map { (weekday: $0, index: $0) }
                : weekdayColumns
            for column in columns {
                guard column.index < cells.count else { continue }
                let cellHTML = cells[column.index]
                if stripTags(cellHTML)
                    .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { continue }
                // Multiple courses in one cell are split by a dashed separator.
                for chunk in splitCourseChunks(cellHTML) {
                    guard var course = parseCourseChunk(
                        chunk, weekday: column.weekday,
                        rowStart: rowRange.lowerBound, rowEnd: rowRange.upperBound
                    ) else { continue }
                    course.name = course.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !course.name.isEmpty else { continue }
                    if seen.insert(course.id).inserted {
                        courses.append(course)
                    }
                }
            }
        }

        courses.sort {
            ($0.weekday, $0.startPeriod, $0.name) < ($1.weekday, $1.startPeriod, $1.name)
        }
        return TimetableResult(
            courses: courses, semesters: semesters,
            selectedSemester: selected, remark: remark
        )
    }

    /// Split a cell holding several courses on its dashed separator.
    static func splitCourseChunks(_ cellHTML: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "[-—–]{3,}") else {
            return [cellHTML]
        }
        let ns = cellHTML as NSString
        var chunks: [String] = []
        var cursor = 0
        for match in regex.matches(in: cellHTML, range: NSRange(location: 0, length: ns.length)) {
            chunks.append(ns.substring(
                with: NSRange(location: cursor, length: match.range.location - cursor)
            ))
            cursor = match.range.location + match.range.length
        }
        chunks.append(ns.substring(from: cursor))
        return chunks
    }

    /// Period range of a grid row, from the leading 节次 column.
    /// Portal variants use "1-2节 08:30-09:50", "第一大节 / 08:30-09:50",
    /// or only clock times, so several fallbacks are tried in order.
    static func rowPeriodRange(from cellHTML: String, fallbackIndex: Int) -> ClosedRange<Int> {
        let text = stripTags(cellHTML)
        // Digits outside clock times are the period numbers.
        let withoutClock = text.replacingOccurrences(
            of: "[0-9]{1,2}\\s*[:：]\\s*[0-9]{2}", with: " ", options: .regularExpression
        )
        let numbers = periodNumbers(from: withoutClock)
        if let first = numbers.first, let last = numbers.last {
            return min(first, last)...max(first, last)
        }
        if let m = matches("第\\s*([一二三四五六七八九十]+)\\s*大节", in: text).first,
           let ordinal = chineseNumber(m[1]), (1...7).contains(ordinal) {
            return (2 * ordinal - 1)...(2 * ordinal)
        }
        if let m = matches("([0-9]{1,2})\\s*[:：]\\s*([0-9]{2})", in: text).first,
           let hour = Int(m[1]), let minute = Int(m[2]) {
            let clock = hour * 60 + minute
            let nearest = (1...12).min {
                abs(PeriodClock.startMinutes(period: $0) - clock)
                    < abs(PeriodClock.startMinutes(period: $1) - clock)
            } ?? 1
            return nearest...nearest
        }
        let start = min(max(2 * fallbackIndex - 1, 1), 12)
        return start...min(start + 1, 14)
    }

    /// 一...十二 as an integer.
    static func chineseNumber(_ text: String) -> Int? {
        let digits: [Character: Int] = [
            "一": 1, "二": 2, "三": 3, "四": 4, "五": 5,
            "六": 6, "七": 7, "八": 8, "九": 9
        ]
        let chars = Array(text)
        guard !chars.isEmpty else { return nil }
        if chars.count == 1 {
            if chars[0] == "十" { return 10 }
            return digits[chars[0]]
        }
        if chars.count == 2 {
            if chars[0] == "十", let unit = digits[chars[1]] { return 10 + unit }
            if chars[1] == "十", let ten = digits[chars[0]] { return ten * 10 }
        }
        return nil
    }

    /// Text inside the element carrying title="老师" / title='老师'.
    /// The portal is inconsistent about the quote style.
    static func titled(_ title: String, in chunk: String) -> String {
        let escaped = NSRegularExpression.escapedPattern(for: title)
        let pattern = "<[^>]*title\\s*=\\s*[\"']" + escaped + "[\"'][^>]*>(.*?)</[^>]+>"
        for m in matches(pattern, in: chunk) {
            let text = cleanLines(stripTags(m[1])).joined(separator: " ")
            if !text.isEmpty { return text }
        }
        return ""
    }

    private static func titleRange(_ title: String, in chunk: String) -> Range<String.Index>? {
        chunk.range(of: "title=\"\(title)\"") ?? chunk.range(of: "title='\(title)'")
    }

    private static func parseCourseChunk(
        _ chunk: String, weekday: Int, rowStart: Int, rowEnd: Int
    ) -> Course? {
        var titledTeacher = titled("老师", in: chunk)
        if titledTeacher.isEmpty { titledTeacher = titled("教师", in: chunk) }
        let titledWeeks = titled("周次(节次)", in: chunk)
        let titledLocation = titled("教室", in: chunk)

        var lines = cleanLines(stripTags(chunk))
        // Portal duplicates each cell's content (one shown, one hidden);
        // keep only the first copy.
        if lines.count >= 2, lines.count % 2 == 0,
           Array(lines.prefix(lines.count / 2)) == Array(lines.suffix(lines.count / 2)) {
            lines = Array(lines.prefix(lines.count / 2))
        }
        guard let first = lines.first, !first.isEmpty else { return nil }

        var name = first
        // If first line looks like weeks/periods, pick the longest
        // Chinese line as the course name instead.
        if name.contains("[") || name.range(of: "^[0-9]", options: .regularExpression) != nil
            || name.range(of: "[\\u4e00-\\u9fa5A-Za-z]", options: .regularExpression) == nil {
            if let candidate = lines.max(by: { $0.count < $1.count }) {
                name = candidate
            }
        }
        var mark = ""
        if name.hasSuffix(" P") || name.hasSuffix(" O") {
            mark = String(name.suffix(1))
            name = String(name.dropLast(2)).trimmingCharacters(in: .whitespaces)
        } else if name.hasSuffix("P") || name.hasSuffix("O") {
            // Portal appends P (partial) / O (overall) reschedule marks.
            let base = String(name.dropLast())
            if !base.isEmpty {
                mark = String(name.suffix(1))
                name = base
            }
        }

        var teacher = ""
        var location = ""
        var weeksText = ""
        var weeks: [Int] = []
        var startPeriod = rowStart
        var endPeriod = rowEnd

        for line in lines.dropFirst() {
            if line.contains("周") && (line.contains("[") || line.contains("节")) {
                // e.g. 7-18(周)[01-02-03-04节]  or  4,7-18周[01-02节]
                weeksText = line
                weeks = parseWeeks(line)
                let periods = periodNumbers(from: bracketPart(line))
                if let s = periods.first, let e = periods.last {
                    startPeriod = s
                    endPeriod = e
                }
            } else if teacher.isEmpty {
                teacher = line
            } else if location.isEmpty {
                location = line
            }
        }

        if !titledTeacher.isEmpty { teacher = titledTeacher }
        if !titledLocation.isEmpty { location = titledLocation }
        if !titledWeeks.isEmpty {
            weeksText = titledWeeks
            weeks = parseWeeks(titledWeeks)
            let periods = periodNumbers(from: bracketPart(titledWeeks))
            if let s = periods.first, let e = periods.last {
                startPeriod = s
                endPeriod = e
            }
        }
        // Name is the text right before the title="老师" element.
        if !titledTeacher.isEmpty,
           let range = titleRange("老师", in: chunk) ?? titleRange("教师", in: chunk) {
            var prefix = String(chunk[..<range.lowerBound])
            // Cut the half-open tag ("<font ") that opens the teacher element,
            // otherwise its tag name leaks into the course name.
            if let tagStart = prefix.lastIndex(of: "<") {
                prefix = String(prefix[..<tagStart])
            }
            if let candidate = cleanLines(stripTags(prefix)).last,
               !candidate.isEmpty, candidate != titledTeacher,
               candidate.range(of: "[\\u4e00-\\u9fa5A-Za-z]", options: .regularExpression) != nil {
                name = candidate
            }
        }
        if name.trimmingCharacters(in: .whitespaces).isEmpty,
           let idx = lines.firstIndex(of: teacher), idx > 0 {
            name = lines[idx - 1]
        }

        return Course(
            name: name, teacher: teacher, location: location,
            weekday: weekday, startPeriod: startPeriod, endPeriod: endPeriod,
            weeksText: weeksText, weeks: weeks, adjustMark: mark
        )
    }

    private static func bracketPart(_ line: String) -> String {
        guard let open = line.firstIndex(of: "["),
              let close = line.firstIndex(of: "]"), open < close else { return "" }
        return String(line[line.index(after: open)..<close])
    }

    /// "1、2节" / "01-02-03-04" / "7-10节" -> period numbers.
    static func periodNumbers(from text: String) -> [Int] {
        matches("([0-9]{1,2})", in: text).compactMap { Int($0[1]) }
            .filter { (1...14).contains($0) }
    }

    /// "7-18(周)" / "4,7-18周" / "7-8,10-14,16-17(周)" -> expanded week list.
    static func parseWeeks(_ text: String) -> [Int] {
        var spec = text
        if let idx = spec.firstIndex(of: "(") { spec = String(spec[..<idx]) }
        if let idx = spec.firstIndex(of: "[") { spec = String(spec[..<idx]) }
        spec = spec.replacingOccurrences(of: "周", with: "")
        var result: [Int] = []
        for part in spec.components(separatedBy: ",") {
            let p = part.trimmingCharacters(in: .whitespaces)
            if p.contains("-") {
                let bounds = p.components(separatedBy: "-").compactMap { Int($0) }
                if bounds.count == 2, bounds[0] <= bounds[1], bounds[1] <= 40 {
                    result.append(contentsOf: bounds[0]...bounds[1])
                }
            } else if let n = Int(p), (1...40).contains(n) {
                result.append(n)
            }
        }
        return Array(Set(result)).sorted()
    }

    // MARK: - Current week

    /// Personal centre shows a progress label like 第17周/22周.
    static func parseCurrentWeek(_ html: String) -> (current: Int, total: Int)? {
        let text = stripTags(html)
        for m in matches("第\\s*([0-9]{1,2})\\s*周\\s*/\\s*([0-9]{1,2})\\s*周", in: text) {
            if let c = Int(m[1]), let t = Int(m[2]), c >= 1, t >= c {
                return (c, t)
            }
        }
        // Attendance header style: 今天是 2026-2027-1 学期第 17 周星期六
        for m in matches("学期第\\s*([0-9]{1,2})\\s*周", in: text) {
            if let c = Int(m[1]), c >= 1 { return (c, 22) }
        }
        return nil
    }

    // MARK: - Student profile

    /// Personal-info page: the portal renders several label/value tables, and
    /// the 家庭成员 table also has a 姓名 column whose value is 「与本人的关系」.
    /// Tables are therefore scanned separately and the one holding 学号 wins.
    static func parseProfile(_ html: String) -> StudentProfile? {
        let labels: Set<String> = [
            "姓名", "学号", "性别", "年级", "院系", "学院", "系部", "专业", "班级", "行政班"
        ]

        func normalised(_ text: String) -> String {
            text.replacingOccurrences(of: "：", with: "")
                .replacingOccurrences(of: ":", with: "")
                .replacingOccurrences(of: "\u{00A0}", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func isLabel(_ text: String) -> Bool { labels.contains(normalised(text)) }
        func isUsable(_ text: String) -> Bool {
            let value = normalised(text)
            return !value.isEmpty && !isLabel(value)
                && !value.contains("关系") && !value.contains("本人")
        }

        let tables = matches("(?s)<table[^>]*>(.*?)</table>", in: html).map { $0[1] }
        let scopes = tables.isEmpty ? [html] : tables

        var best: [String: String] = [:]
        for scope in scopes {
            var fields: [String: String] = [:]
            for row in matches("<tr[^>]*>(.*?)</tr>", in: scope) {
                let cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", in: row[1]).map {
                    cleanLines(stripTags($0[1])).joined(separator: " ")
                }
                guard cells.count >= 2 else { continue }
                // Header rows repeat several labels ("姓名 | 与本人关系 | ...").
                if cells.filter({ isLabel($0) }).count >= 2 { continue }
                for index in 0..<(cells.count - 1) {
                    let key = normalised(cells[index])
                    guard labels.contains(key), isUsable(cells[index + 1]) else { continue }
                    if fields[key] == nil {
                        fields[key] = normalised(cells[index + 1])
                    }
                }
            }
            // The student's own table always carries 学号; the family table does not.
            if fields["学号"] != nil && fields["姓名"] != nil {
                best = fields
                break
            }
            if best.isEmpty && fields["姓名"] != nil {
                best = fields
            }
        }

        // Fallback for pages that write "姓名：张三" as running text.
        if best.isEmpty {
            let text = stripTags(html)
            for label in labels {
                for m in matches(label + "[：:]\\s*([^\\s<>]{1,20})", in: text)
                where isUsable(m[1]) {
                    best[label] = normalised(m[1])
                    break
                }
            }
        }

        let name = best["姓名"] ?? ""
        // A real name is 2-6 Chinese characters without spaces.
        let validName = name.range(of: "^[\\u4e00-\\u9fa5]{2,6}$", options: .regularExpression) != nil
        let profile = StudentProfile(
            name: validName ? name : "",
            studentID: best["学号"] ?? "",
            college: best["学院"] ?? best["院系"] ?? best["系部"] ?? "",
            major: best["专业"] ?? "",
            className: best["班级"] ?? best["行政班"] ?? "",
            grade: best["年级"] ?? "",
            gender: best["性别"] ?? ""
        )
        return profile.isEmpty ? nil : profile
    }

    // MARK: - Grades

    /// Find an iframe src inside a frame page (grades list lives in an iframe).
    static func iframeSource(_ html: String) -> String? {
        for m in matches("<iframe[^>]*src=\"([^\"]+)\"", in: html) {
            let src = decodeEntities(m[1])
            if !src.isEmpty { return src }
        }
        return nil
    }

    /// Parse a grades table by matching header column names.
    /// Known columns: 开课学期 / 课程名称 / 总评成绩 / 学分 / 课程性质 ...
    static func parseGrades(_ html: String) -> [GradeItem] {
        let rows = matches("<tr[^>]*>(.*?)</tr>", in: html)
        var headerIndex: [String: Int] = [:]
        var items: [GradeItem] = []

        for row in rows {
            let cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", in: row[1])
                .map { cleanLines(stripTags($0[1])).joined(separator: " ") }
            guard cells.count >= 4 else { continue }

            if cells.contains(where: { $0.contains("课程名称") }) {
                headerIndex = [:]
                for (i, c) in cells.enumerated() { headerIndex[c] = i }
                continue
            }
            guard let nameIdx = headerIndex.first(where: { $0.key.contains("课程名称") })?.value,
                  nameIdx < cells.count, !cells[nameIdx].isEmpty else { continue }

            func value(_ keywords: [String]) -> String {
                for (key, idx) in headerIndex where keywords.contains(where: { key.contains($0) }) {
                    if idx < cells.count { return cells[idx] }
                }
                return ""
            }

            items.append(GradeItem(
                semester: value(["开课学期", "学年学期"]),
                courseName: cells[nameIdx],
                score: value(["总评成绩", "成绩"]),
                credit: value(["学分"]),
                courseNature: value(["课程性质", "课程属性"])
            ))
        }
        return items
    }
}
