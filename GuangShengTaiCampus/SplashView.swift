import SwiftUI

/// 应用图标的矢量复刻：蓝底 + 白色日历 + 三条深蓝横线。
/// 与 Android 的 launcher 图标、官网的 app-icon.svg 保持同一套图形。
struct AppIconMark: View {
    var size: CGFloat = 88

    private var k: CGFloat { size / 108 }
    private let blue = Color(red: 0.306, green: 0.424, blue: 0.600)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24 * k, style: .continuous)
                .fill(blue)

            // 日历主体
            RoundedRectangle(cornerRadius: 7 * k, style: .continuous)
                .fill(.white)
                .frame(width: 47 * k, height: 53 * k)
                .offset(x: 3.5 * k, y: 6.5 * k)

            // 装订环
            Capsule()
                .fill(.white)
                .frame(width: 6 * k, height: 13 * k)
                .offset(x: -13 * k, y: -21.5 * k)
            Capsule()
                .fill(.white)
                .frame(width: 6 * k, height: 13 * k)
                .offset(x: 13 * k, y: -21.5 * k)

            // 课表线条
            Rectangle()
                .fill(blue)
                .frame(width: 36 * k, height: 6 * k)
                .offset(x: 3 * k, y: 1 * k)
            Rectangle()
                .fill(blue)
                .frame(width: 22 * k, height: 6 * k)
                .offset(x: -4 * k, y: 12 * k)
            Rectangle()
                .fill(blue)
                .frame(width: 28 * k, height: 6 * k)
                .offset(x: -1 * k, y: 23 * k)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 24 * k, style: .continuous))
    }
}

/// 开屏动画：流动渐变背景 + 图标弹入 + by Hanhanha 浮现，约 1.8 秒后由调用方淡出。
struct SplashView: View {
    @State private var phase: CGFloat = 0
    @State private var glowScale: CGFloat = 0.9
    @State private var iconScale: CGFloat = 0.72
    @State private var iconOpacity: Double = 0
    @State private var byOpacity: Double = 0

    private let colors = [
        Color(red: 0.208, green: 0.376, blue: 0.561),
        Color(red: 0.306, green: 0.424, blue: 0.600),
        Color(red: 0.247, green: 0.478, blue: 0.369),
        Color(red: 0.369, green: 0.545, blue: 0.753)
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colors,
                startPoint: UnitPoint(x: -0.3 + phase * 1.6, y: 0),
                endPoint: UnitPoint(x: 0.7 + phase * 1.6, y: 1)
            )
            .ignoresSafeArea()

            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.28), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 200
                    )
                )
                .frame(width: 420, height: 420)
                .scaleEffect(glowScale)
                .blur(radius: 10)

            VStack(spacing: 20) {
                AppIconMark(size: 88)
                    .shadow(color: .black.opacity(0.35), radius: 22, x: 0, y: 14)
                    .scaleEffect(iconScale)
                    .opacity(iconOpacity)

                Text("by Hanhanha")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.93))
                    .tracking(2.2)
                    .opacity(byOpacity)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 5.2).repeatForever(autoreverses: true)) {
                phase = 1
                glowScale = 1.08
            }
            withAnimation(.spring(response: 0.85, dampingFraction: 0.68)) {
                iconScale = 1
            }
            withAnimation(.easeOut(duration: 0.42)) {
                iconOpacity = 1
            }
            withAnimation(.easeOut(duration: 0.45).delay(0.22)) {
                byOpacity = 1
            }
        }
    }
}
