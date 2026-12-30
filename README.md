# 广生态校园

广东生态工程职业学院教务系统客户端（第一版只做教务系统，AIC 后续再加）。
iOS 用 SwiftUI，Android 用 Kotlin + Jetpack Compose，两端都直接访问学校教务页面解析，不经过任何第三方服务器。

## 功能（第一版）

- 教务登录：内嵌学校登录页（图形验证码），登录后保存会话 cookie；账号密码只在教务页面输入，App 不保存。
- 今日课程 / 周课表：直调 `GET /jsxsd/xskb/xskb_list.do?xnxq01id=<学期>&zc=` 解析 HTML 表格；切周、切学期、下拉刷新、本地缓存离线可看。
- 当前教学周：从个人中心「第N周/M周」进度条解析校准，不写死开学日期。
- 上课提醒：本地通知，默认提前 30 分钟，可开关、可改提前时间。
- 成绩：原生解析尝试，失败自动回退内嵌教务成绩页。
- 考试安排：接口路径未确认，第一版内嵌教务页面查看。
- 作息时间：按学校 2026 级作息表内置于 `PeriodClock`（上午 1-4 节 08:30-11:20，中午 12:20-13:50，下午 5-8 节 14:10-17:30，晚上 9-12 节 18:30-21:40）。
- 个人信息：从教务个人信息页读取姓名/学号/学院/专业/班级，显示在「我的」页，支持本机头像与昵称。

注意：学校域名对境外网络不通，请使用国内网络或校园网；连不上时 App 会明确提示网络问题。

## Android 版

`android/` 是独立 Gradle 工程（Kotlin 2.0 + AGP 8.7 + Compose BOM，minSdk 26 / targetSdk 35），功能与 iOS 对齐：

- 登录：离屏 WebView 驱动学校登录表单，验证码单独下载显示，另有「网页登录」兜底
- 课表：周次横条、列表 / 网格切换、跨节合并、按课名稳定配色、点开看详情
- 今日 / 成绩考试 / 生活 / 我的；上课提醒用 AlarmManager + 通知渠道
- 深浅色：跟随系统 / 浅色 / 深色，同时同步窗口背景与系统栏图标

本机没有 Android SDK 时一律走云端构建：

```bash
# 云端：push 到 main 或手动触发 .github/workflows/android.yml
# 产物：artifact GuangShengTaiCampus-android-apk（app-debug / app-release 都是可侧载的签名 APK）
```

本地如需编译，先用 Android Studio 打开 `android/` 目录，或安装 Android SDK 后执行 `gradle assembleDebug`。
仓库内只有 `gradle/wrapper/gradle-wrapper.properties`（没有 wrapper jar），CI 用 `gradle-version: wrapper` 安装同一版本。

## 官网

在线访问：<https://hanhanha-114514.github.io/gstxy/>（GitHub Pages，源为 `main` 分支的 `docs/` 目录）

`docs/` 是纯静态官网，包含软件介绍、发布页、安装页、关于页四部分：

```
docs/index.html      软件介绍（痛点 + 功能 + 常见问题）
docs/releases.html   发布页（版本、更新日志、下载入口）
docs/install.html    安装页（Android APK / iOS 侧载步骤、权限说明）
docs/about.html      关于页（数据与隐私、技术实现、免责声明）
docs/assets/         样式与深浅色切换脚本
```

## 构建

工程用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 生成，不手写 `.xcodeproj`：

```bash
brew install xcodegen
xcodegen generate
open GuangShengTaiCampus.xcodeproj
```

云端构建：push 到 `main` 或手动触发 GitHub Actions（`.github/workflows/build.yml`），
在 macOS runner 上编译未签名 IPA 并作为 artifact 上传（`GuangShengTaiCampus-unsigned-ipa`）。

- Bundle ID：`com.S8357.HIV`（与自签证书描述文件一致）
- 显示名：广生态校园；iPhone only；iOS 17+

## 签名安装

下载未签名 IPA 后，用自己的 p12 + mobileprovision 描述文件签名再安装，例如：

- 爱思助手 / Sideloadly / AltStore 等工具导入 IPA，选择证书与描述文件签名安装。
- 描述文件绑定的 Bundle ID 必须与 `com.S8357.HIV` 一致，设备需在描述文件内。
- 证书到期后需换新证书重新签名；App 数据（课表缓存、提醒设置）保存在本机。

## 目录

```
project.yml                  XcodeGen 工程定义
.github/workflows/build.yml  云端编译未签名 IPA
.github/workflows/android.yml 云端编译 Android APK
scripts/make_icon.py         生成 App 图标（纯标准库，缺失时自动补）
GuangShengTaiCampus/         SwiftUI 源码
  GuangShengTaiCampusApp.swift / ContentView.swift
  LoginView.swift            内嵌教务登录
  ScheduleViews.swift        今日 / 周课表
  OtherViews.swift           成绩 / 考试 / 我的
  Components.swift           磨砂玻璃组件 + 液态玻璃底栏
  Session.swift              会话 cookie 同步 + 教务请求
  ScheduleStore.swift        课表缓存 / 当前周校准 / 本地通知
  HTMLParser.swift           教务 HTML 解析（无第三方依赖）
  Models.swift
android/                     Kotlin + Compose 工程
  app/src/main/java/com/gdsty/campus/
    MainActivity.kt / AppRoot.kt   入口与底部导航
    LoginEngine.kt / LoginScreen.kt 离屏 WebView 登录 + 登录界面
    TodayScreen.kt / WeekScreen.kt  今日 / 课表（网格与列表）
    GradesScreen.kt / LifeScreen.kt / ProfileScreen.kt
    HtmlParser.kt / JwClient.kt     与 iOS 同一套解析与请求逻辑
    ScheduleStore.kt / Reminders.kt 缓存、周次换算、上课提醒
    Theme.kt / Components.kt        深浅色主题与通用组件
docs/                        静态官网（介绍 / 发布 / 安装 / 关于）
```

代码不含任何账号、密码、学号或个人信息。

构建状态：GitHub Actions 自动编译未签名 IPA 与 Android APK。






