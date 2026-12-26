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
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(course.startTimeText)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Theme.ink)
                Text(course.endTimeText)
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(Theme.secondary)
            }
            .frame(width: 48, alignment: .leading)

            Rectangle()
                .fill(Theme.hairline)
                .frame(width: 0.8)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(course.name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Theme.ink)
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
                        Label(course.location, systemImage: "mappin")
                    }
                    if !course.teacher.isEmpty {
                        Label(course.teacher, systemImage: "person")
                    }
                    Text(course.periodText)
                }
                .font(.system(size: 12))
                .foregroundColor(Theme.secondary)
                if course.hasLocalTimeCorrection {
                    Text("已按实际 10:00 上课修正（教务显示 10:20）")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.accent)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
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
