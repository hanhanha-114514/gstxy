import SwiftUI
import UIKit

/// Soft Frosted Glass palette: light grey-white, thin hairlines, flat.
enum Theme {
    private static func adaptive(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(UIColor { trait in
            let c = trait.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
    static let background = adaptive(light: (0.955, 0.96, 0.97), dark: (0.07, 0.08, 0.10))
    static let ink = adaptive(light: (0.16, 0.18, 0.21), dark: (0.93, 0.94, 0.96))
    static let secondary = adaptive(light: (0.45, 0.48, 0.53), dark: (0.62, 0.65, 0.70))
    static let hairline = adaptive(light: (0.85, 0.87, 0.89), dark: (0.25, 0.27, 0.30))
    static let accent = adaptive(light: (0.30, 0.42, 0.58), dark: (0.55, 0.70, 0.90))
    static let card = adaptive(light: (1, 1, 1), dark: (0.13, 0.14, 0.17))
}

struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(Theme.card.opacity(0.62))
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 0.6)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

struct CourseRow: View {
    let course: Course

    private var tint: Color { CoursePalette.color(for: course.name) }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(tint)
                .frame(width: 3.5, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(course.startTimeText)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(Theme.ink)
                Text(course.endTimeText)
                    .font(.system(size: 11, design: .rounded))
                    .foregroundColor(Theme.secondary)
            }
            .frame(width: 46, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(course.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Theme.ink)
                        .lineLimit(2)
                    if !course.adjustMark.isEmpty {
                        Text(course.adjustMark == "P" ? "部分调课" : "整体调课")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.orange)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .overlay(Capsule().stroke(Color.orange.opacity(0.5), lineWidth: 0.6))
                    }
                }
                HStack(spacing: 8) {
                    if !course.location.isEmpty {
                        Label(course.location, systemImage: "mappin.and.ellipse")
                    }
                    if !course.teacher.isEmpty {
                        Label(course.teacher, systemImage: "person")
                    }
                    Text(course.periodText)
                }
                .font(.system(size: 11))
                .foregroundColor(Theme.secondary)
                .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
    }
}

/// Stable pastel colour per course name, so the same course keeps the same
/// colour in the list and in the grid, in light and dark mode.
enum CoursePalette {
    private static let lightPalette: [(r: Double, g: Double, b: Double)] = [
        (0.83, 0.89, 0.97), (0.83, 0.94, 0.88), (0.98, 0.90, 0.83), (0.97, 0.86, 0.89),
        (0.89, 0.87, 0.96), (0.98, 0.95, 0.82), (0.84, 0.94, 0.95), (0.91, 0.92, 0.94)
    ]
    private static let darkPalette: [(r: Double, g: Double, b: Double)] = [
        (0.17, 0.24, 0.36), (0.16, 0.29, 0.24), (0.36, 0.27, 0.17), (0.35, 0.20, 0.25),
        (0.24, 0.21, 0.36), (0.31, 0.29, 0.16), (0.14, 0.29, 0.30), (0.24, 0.26, 0.30)
    ]

    static func color(for name: String) -> Color {
        let index = abs(stableHash(name)) % lightPalette.count
        return Color(UIColor { trait in
            let pair = trait.userInterfaceStyle == .dark
                ? darkPalette[index] : lightPalette[index]
            return UIColor(red: pair.r, green: pair.g, blue: pair.b, alpha: 1)
        })
    }

    private static func stableHash(_ text: String) -> Int {
        var hash = 0
        for scalar in text.unicodeScalars {
            hash = (hash &* 31 &+ Int(scalar.value)) % 100_000
        }
        return hash
    }
}

/// Course detail sheet shown when a block in the week grid is tapped.
struct CourseDetailSheet: View {
    let course: Course
    @Environment(\.dismiss) private var dismiss

    private var tint: Color { CoursePalette.color(for: course.name) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(tint)
                            .frame(width: 6, height: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(course.name)
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundColor(Theme.ink)
                            Text("\(course.timeRangeText) · \(course.periodText)")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    GlassCard {
                        VStack(spacing: 12) {
                            detailRow("地点", course.location.isEmpty ? "未填写" : course.location)
                            Divider().background(Theme.hairline)
                            detailRow("教师", course.teacher.isEmpty ? "未填写" : course.teacher)
                            Divider().background(Theme.hairline)
                            detailRow("周次", course.weeksText.isEmpty ? "每周" : course.weeksText)
                            if !course.adjustMark.isEmpty {
                                Divider().background(Theme.hairline)
                                detailRow(
                                    "调课",
                                    course.adjustMark == "P" ? "部分周次调课" : "整体调课"
                                )
                            }
                        }
                        .padding(16)
                    }
                }
                .padding(20)
            }
            .background(Theme.background)
            .navigationTitle("课程详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(Theme.secondary)
                .frame(width: 46, alignment: .leading)
            Text(value)
                .font(.system(size: 14))
                .foregroundColor(Theme.ink)
            Spacer(minLength: 0)
        }
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .light))
                .foregroundColor(Theme.secondary)
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(Theme.ink)
            Text(message)
                .font(.system(size: 13))
                .foregroundColor(Theme.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 24)
    }
}

/// Apple-style liquid glass bottom bar: floating capsule, glass pill behind
/// the selected item, drag to slide, spring overshoot on release.
struct LiquidTabBar: View {
    struct Item: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    let items: [Item]
    @Binding var selection: Int
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let count = CGFloat(items.count)
            let slot = geo.size.width / count
            let selectedIndex = CGFloat(items.firstIndex { $0.id == selection } ?? 0)
            let pillX = min(
                max(selectedIndex * slot + dragOffset, 0),
                geo.size.width - slot
            )

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.45))
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.65), lineWidth: 0.8))
                    .shadow(color: Color.black.opacity(0.10), radius: 14, x: 0, y: 5)

                Capsule()
                    .fill(Color.white.opacity(0.75))
                    .overlay(Capsule().stroke(Color.white.opacity(0.9), lineWidth: 0.8))
                    .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 2)
                    .frame(width: slot - 8, height: 48)
                    .offset(x: pillX + 4)
                    .scaleEffect(isDragging ? 1.06 : 1.0)

                HStack(spacing: 0) {
                    ForEach(items) { item in
                        VStack(spacing: 2) {
                            Image(systemName: item.icon)
                                .font(.system(size: 19, weight: .regular))
                            Text(item.title)
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(item.id == selection ? Theme.ink : Theme.secondary)
                        .frame(width: slot, height: 56)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) {
                                selection = item.id
                            }
                        }
                    }
                }
            }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        isDragging = true
                        dragOffset = value.translation.width
                        let target = Int(
                            ((selectedIndex * slot + value.translation.width) / slot)
                                .rounded()
                        )
                        let clamped = min(max(target, 0), items.count - 1)
                        if items[clamped].id != selection {
                            selection = items[clamped].id
                            dragOffset = value.translation.width
                                - CGFloat(clamped - Int(selectedIndex)) * slot
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) {
                            dragOffset = 0
                            isDragging = false
                        }
                    }
            )
        }
        .frame(height: 56)
        .padding(.horizontal, 18)
    }
}

/// Circular avatar: the chosen local photo, otherwise the nickname's first
/// character on a tinted gradient (no photo upload, everything stays on device).
struct AvatarView: View {
    let image: UIImage?
    let name: String
    var size: CGFloat = 64

    private var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "生" : String(trimmed.prefix(1))
    }

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [Theme.accent, Theme.accent.opacity(0.55)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                Text(initial)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(Theme.hairline, lineWidth: 0.8))
    }
}
