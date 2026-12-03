# 留言墙（message_wall）

课堂实时留言墙的 Flutter 教学示例。学生扫码加入一面墙，发文字、点赞；网页大屏实时滚动显示。

这是「客户端-服务器」架构的例子：手机 App 是客户端，自己有一个服务端（部署在 Vercel），数据存在服务端，所有客户端和大屏看到的是同一份数据。同系列的「看唱改」演示的是手机直接调大模型、不经过自己的服务器，两者正好是一对。

## 界面预览

<table>
<tr><td width="33%" align="center"><img src="screenshots/ios_01_join.png?v=2" width="100%" alt="iOS 加入页" /></td><td width="33%" align="center"><img src="screenshots/ios_02_wall.png?v=2" width="100%" alt="iOS 墙页" /></td><td width="33%" align="center"><img src="screenshots/ios_04_settings.png?v=2" width="100%" alt="iOS 设置" /></td></tr>
<tr><td colspan="3" align="center"><em>iOS</em></td></tr>
</table>

<table>
<tr><td width="33%" align="center"><img src="screenshots/ios_03_wall_empty.png?v=2" width="100%" alt="iOS 空墙" /></td><td width="33%" align="center"><img src="screenshots/ios_05_about.png?v=2" width="100%" alt="iOS 关于" /></td><td width="33%" align="center"><img src="screenshots/ios_06_wall_dark.png?v=2" width="100%" alt="iOS 深色模式" /></td></tr>
<tr><td colspan="3" align="center"><em>iOS：空墙 · 关于 · 深色模式</em></td></tr>
</table>

<table>
<tr><td width="25%" align="center"><img src="screenshots/android_01_wall.png?v=2" width="100%" alt="Android 墙页" /></td></tr>
<tr><td colspan="1" align="center"><em>Android（模拟器截图）</em></td></tr>
</table>

**网页大屏**（投在教室投影上，右上角是加入二维码）：

<table>
<tr><td width="25%" align="center"><img src="screenshots/board_desktop.png" width="100%" alt="网页大屏" /></td></tr>
</table>

## 下载安装

- **iOS**：已上架 App Store，[App Store 页面](https://apps.apple.com/hk/app/id6841939403)（港澳台及其他国家/地区可下载；因需先完成安全评估，中国大陆区暂未上架）
- **Android**：扫码或从 [Releases](https://github.com/thiswind/message_wall/releases/latest) 下载 APK 安装

<table>
<tr><td width="25%" align="center"><img src="screenshots/download_qr.png" width="100%" alt="Android 版下载二维码" /></td></tr>
</table>

扫码后若微信拦截下载，请点右上角菜单 →「在浏览器打开」，浏览器下载后点击安装（需允许安装未知来源应用）。

**装好之后**：服务端地址已预填（`https://wall.mapp-2026f.dev-learn-hub.me`），打开就能用：新建一面墙，把墙号或二维码告诉学生，大屏打开 `https://wall.mapp-2026f.dev-learn-hub.me/?pin=墙号`。

## 功能

- **加入一面墙**：输四位墙号、扫二维码、或回到上次的墙
- **发留言**：昵称 + 颜色 + 文字，3 秒内出现在所有人的屏幕上
- **点赞**：点便签上的爱心
- **网页大屏**：便签网格、实时刷新、右上角加入二维码，投屏用
- **设置**：服务端地址、昵称、颜色；关于页

## 它演示了什么

| 层 | 在哪 | 做什么 |
|:--|:--|:--|
| 客户端 | `lib/`（Flutter） | 界面、扫码、每 3 秒轮询一次拉最新留言 |
| 服务端 | `server/api/`（Vercel Functions） | 四个接口：建墙 / 读墙 / 发留言 / 点赞 |
| 存储 | Vercel Blob | 每面墙一个 JSON 对象，持久保存 |
| 大屏 | `server/api/board.js` | 一个网页，2.5 秒轮询一次 |

客户端和服务器之间就四个 HTTP 接口，全部在 `lib/api/wall_api.dart` 里，一眼能看完：

```
GET  /api/wall                 新建一面墙（返回 pin 和 joinUrl）
GET  /api/wall?pin=1234        读这面墙（不存在返回 404）
POST /api/wall?pin=1234        发一条留言（body: nick, text, color）
POST /api/wall?pin=1234&like=留言id   给这条留言点一个赞
```

## 开发

```bash
flutter pub get
flutter test
flutter run -d <device-id>
```

服务端本地跑（不用 Vercel CLI）：

```bash
cd server
npm install
node tool/dev-server.mjs 5301     # http://127.0.0.1:5301
```

本地没有 Blob 凭据时数据存进程内存，重启就没了；线上在 Vercel 上自动用项目连接的 Blob store。

```
lib/
├── main.dart                 入口：加入页 ↔ 墙页
├── theme.dart                颜色、字号、圆角（浅色 / 深色）
├── api/
│   ├── wall_api.dart         四个接口的封装
│   └── prefs.dart            服务端地址 / 昵称 / 颜色 / 上次的墙
└── pages/
    ├── join_page.dart        加入页：输墙号 / 新建 / 扫码
    ├── wall_page.dart        墙页：便签流 + 输入栏 + 大屏入口
    ├── scan_page.dart        扫码
    ├── profile_page.dart     设置
    └── about_page.dart       关于
server/
├── api/
│   ├── _lib.js               存储层（Blob 或内存）
│   ├── wall.js               四个接口
│   └── board.js              网页大屏
├── vercel.json               路由：/ → /api/board
└── tool/
    ├── dev-server.mjs        本地运行
    └── deploy.mjs            部署到 Vercel（REST API）
```

集成测试覆盖了完整用户路径（加入、发留言、设置、关于），在 `integration_test/`。

## 隐私

留言内容存在服务端（Vercel Blob），不关联任何账号；昵称是自己起的。[MIT License](LICENSE)
