# 广生态校园 iOS App

广东生态工程职业学院教务系统客户端（第一版只做教务系统，AIC 后续再加）。
SwiftUI 原生界面，课表/成绩直接调用学校教务页面接口解析，不经过任何第三方服务器。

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
```

代码不含任何账号、密码、学号或个人信息。

构建状态：GitHub Actions 自动编译未签名 IPA。





