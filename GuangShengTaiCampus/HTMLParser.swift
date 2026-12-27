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
            .map { $0.trimmingCharacters(in: .whitespaces) }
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
        // Each cell carries two divs (detailed + simple, toggled by the
        // portal's 放大 checkbox). Try removing each variant and keep the
        // parse with the most named courses.
        let variants = [
            html,
            html.replacingOccurrences(
                of: "(?s)<div[^>]*class=\"kbcontent1\"[^>]*>.*?</div>",
                with: "", options: [.regularExpression, .caseInsensitive]
            ),
            html.replacingOccurrences(
                of: "(?s)<div[^>]*class=\"kbcontent\"[^>]*>.*?</div>",
                with: "", options: [.regularExpression, .caseInsensitive]
            )
        ]
        var best: TimetableResult?
        var bestScore = -1
        for variant in variants {
            let result = parseTimetableVariant(variant)
            let score = result.courses.filter {
                !$0.name.trimmingCharacters(in: .whitespaces).isEmpty && !$0.weeks.isEmpty
            }.count
            if score > bestScore {
                bestScore = score
                best = result
            }
        }
        return best ?? parseTimetableVariant(html)
    }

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

        let rows = matches("<tr[^>]*>(.*?)</tr>", in: html)
        for row in rows {
            let cells = matches("<t[dh][^>]*>(.*?)</t[dh]>", in: row[1]).map { $0[1] }
            guard cells.count >= 2 else { continue }

            let firstText = stripTags(cells[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            if firstText.contains("备注") {
                remark = cleanLines(stripTags(row[1])).joined(separator: " ")
                continue
            }
            // Header row contains 星期一 etc. in later cells; first cell is 节次/时间.
            // Only the first line holds period numbers (later lines are clock times).
            let firstLine = cleanLines(firstText).first ?? ""
            let rowPeriods = periodNumbers(from: firstLine)
            guard let rowStart = rowPeriods.first else { continue }
            let rowEnd = rowPeriods.last ?? rowStart

            for weekday in 1...7 {
                let idx = weekday // cells[0] is the period column
                guard idx < cells.count else { break }
                let cellHTML = cells[idx]
                if stripTags(cellHTML).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    continue
                }
                // Multiple courses in one cell are split by a dashed separator.
                let chunks = cellHTML.components(separatedBy: "---------------------")
                for chunk in chunks {
                    guard let course = parseCourseChunk(
                        chunk, weekday: weekday, rowStart: rowStart, rowEnd: rowEnd
                    ) else { continue }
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

    private static func parseCourseChunk(
        _ chunk: String, weekday: Int, rowStart: Int, rowEnd: Int
    ) -> Course? {
        // Detailed div anchors fields with title attributes; prefer those.
        func titled(_ title: String) -> String {
            for m in matches("<[^>]*title=\"\(title)\"[^>]*>(.*?)</[^>]+>", in: chunk) {
                let text = cleanLines(stripTags(m[1])).joined(separator: " ")
                if !text.isEmpty { return text }
            }
            return ""
        }
        let titledTeacher = titled("老师")
        let titledWeeks = titled("周次\\(节次\\)")
        let titledLocation = titled("教室")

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
        if name.contains("[") || name.range(of: "^[0-9]", options: .regularExpression) != nil {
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
           let range = chunk.range(of: "title=\"老师\"") {
            let prefix = String(chunk[..<range.lowerBound])
            if let candidate = cleanLines(stripTags(prefix)).last,
               !candidate.isEmpty, candidate != titledTeacher {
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
