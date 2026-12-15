# 从安装到第一次对话

[English](GETTING_STARTED.en.md) · **简体中文**

[选择安装方式](README.zh-CN.md#获取应用) · [验证下载文件](RELEASE_NOTES.zh-CN.md#验证下载文件) · [在外面使用](#在外面使用) · [语音设置](#让-skydive-听见你) · [常见问题](#常见问题)

只想看桌面，完成前三步就可以了。想和 Skydive 说话，继续做第 4、5 步。Mac 窗口底部的「新手引导」和手机首页的「图文教程」都能随时打开。

<p align="center"><img src="assets/tutorial.png" height="385" alt="手机图文教程，点左上角目录可直达每一步"></p>

**切换语言**　两端默认跟随系统语言。Mac 点击面板顶部的地球图标，Android 点击首页底部「语言」，选择「简体中文」「English」或「跟随系统」。

## 1　装好两端，允许 Mac 共享画面

**Mac** · 打开下载或构建的 PKG。想用手机说话，保留安装器里的 **Skydive Mobile Mic**，完成安装后直接打开应用。只看画面或测音，可以点「自定」取消勾选麦克风组件。

若 macOS 提示无法验证开发者，先核实文件来源与完整性。对自己构建或确认可信的安装包，可在「系统设置 → 隐私与安全性」下方点「仍要打开」。[查看 Apple 的打开说明](https://support.apple.com/zh-cn/102445)

**Android** · 打开 APK，点「安装」。遇到安装来源提示，在系统设置中为下载这个文件的浏览器或文件管理器开启「允许来自此来源」，安装后可关闭。[查看 Android 安装说明](https://support.google.com/android/answer/9457058?hl=zh-Hans)

**iOS · Coming soon**

1. 打开「应用程序 → Skydive Mobile」，点「允许屏幕录制」。
2. 在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」打开 **Skydive Mobile**。部分系统显示为「屏幕录制」。[查看 Apple 的录屏设置说明](https://support.apple.com/guide/mac-help/control-access-screen-system-audio-recording-mchld6aa7d23/mac)
3. 按系统提示重新打开 App，点「重新检查」。看到「屏幕录制已允许」就可以继续。窗口关掉后，点屏幕右上角菜单栏的双箭头就能找回。

<p align="center"><img src="shared/guide/step-0.png" width="410" alt="Mac 新手引导第一步，允许屏幕录制和重新检查"></p>

## 2　选好网络和屏幕

**在同一个 Wi-Fi 下**，在 Mac 选「同一网络」。系统询问本地网络权限时，点「允许」。Mac 引导里的「打开本地网络权限」可以直接前往设置。

### 在外面使用

打算用手机流量连接，第一次配对时就选「外出 · Tailscale」。

1. 在 [Mac 和手机安装 Tailscale](https://tailscale.com/download)，用同一个账号登录。按系统提示允许添加 VPN 配置，确认两端已连接。
2. 在 Mac 打开 [Tailscale DNS 控制台](https://login.tailscale.com/admin/dns)，启用 **MagicDNS**，再到 **HTTPS Certificates** 点 **Enable HTTPS**。[查看 HTTPS 设置说明](https://tailscale.com/docs/how-to/set-up-https-certificates)
3. 在 Mac 菜单栏打开 Tailscale，确认已安装命令行工具。返回 Skydive Mobile，选「外出 · Tailscale」。

**Tailscale 显示 Connected，启动主机仍提示启用 HTTPS？** 外出模式通过 [Tailscale Serve](https://tailscale.com/docs/reference/tailscale-cli/serve) 提供服务，需要这台 Mac 的 HTTPS 域名。使用官方托管网络时，请在当前账号的 [DNS 控制台](https://login.tailscale.com/admin/dns) 核对 MagicDNS 和 HTTPS Certificates。[签发证书](https://tailscale.com/docs/how-to/set-up-https-certificates)后，设备域名会出现在公开的证书日志中。若名称包含敏感信息，请先改名。

自建网络需确认是否支持 Serve。[Headscale](https://headscale.net/stable/about/features/) 支持 MagicDNS，暂未支持 Serve。两端在同一 Wi-Fi 时，选择「同一网络 → 启动主机 → 添加手机」。跨网使用时，将两端切换至支持 Serve 和 HTTPS 的网络后重新配对。

接下来两种网络的步骤相同。选「共享屏幕」，多显示器用户选能看到 Skydive 的那一块。手机声音先选「仅测音」，再点「启动主机」。看到「等待手机连接」后，点「添加手机」。

<p align="center">
  <img src="shared/guide/host.png" width="365" alt="Mac 主机选择同一网络、共享屏幕和仅测音，点启动主机">
  <img src="shared/guide/add.png" width="365" alt="Mac 主机启动后点添加手机">
</p>

## 3　拿起手机扫码

Mac 会弹出一个二维码。保持窗口打开，拿起手机，打开 **Skydive Mobile**。下面左图里的码是示例，配对时请扫自己 Mac 上的码。

<p align="center">
  <img src="shared/guide/pair.png" height="315" alt="Mac 上的配对码示例，每个码仅限一次，五分钟内有效">
  <img src="assets/android.png" height="315" alt="Android 首页，点扫描配对码">
</p>

- **Android** 点「扫描配对码」。核对 Mac 地址后点「连接」。扫码由 Google Play 服务提供。手机上缺少这项服务时，用下方的「从相册识别」或「粘贴链接」。
- **用图片配对**，在 Mac 截一张只含这一个完整二维码的图，私下传到自己的手机。点「从相册识别」，选中图片并核对地址。
- **用链接配对**，在 Mac 点「复制配对链接」，通过私人渠道传给自己的手机。在手机复制完整链接，回到 App 点「粘贴链接」。

每个码有效 5 分钟，只能用一次。过期后在 Mac 再点「添加手机」。配对码和链接只给自己的手机使用。

**看到 Mac 桌面，就配好了。** 下次直接点「连接 Mac」。一台 Mac 能配对多部手机，每次只接入一部。换手机前，先在原来的手机点「断开」。

## 让 Skydive 听见你

### 4　先测音，再切换输入

1. 竖起手机。在 Android 上点「按住测音」。系统询问麦克风权限时点「允许」。再按住测音说一句话，观察音量条或电平百分比。
2. 在 Mac 新手引导点「停止主机，准备切换」，再点「使用手机麦克风启动主机」。如果已经回到主机页，点「停止主机」，选择「手机麦克风」后重新启动。
3. 在引导里点「切换 Mac 输入」，或在主机页点「将 Mac 声音输入切换到手机」。打开「声音设置」，确认**输入选 Skydive Mobile Mic，输出保留扬声器或耳机**。
4. 手机点「重新连接」或在首页点「连接 Mac」。底部会显示「按住说话」。

<p align="center"><img src="shared/guide/mic.png" width="410" alt="主机选择手机麦克风模式，使用切换输入按钮"></p>

### 5　开口说第一句话

1. 在 Mac 的 [ChatGPT 桌面版](https://chatgpt.com/download/)登录，点头像旁的 [Skydive](https://learn.chatgpt.com/docs/features/skydive)。跟随提示允许 ChatGPT 录屏、控制 Mac 和使用麦克风，确认使用的输入设备是 Skydive Mobile Mic。
2. 在 Skydive Mobile 点「打开辅助功能」，在「系统设置 → 隐私与安全性 → 辅助功能」为 **Skydive Mobile** 打开开关。回到主机，打开「允许已配对手机打开 Skydive 和发送语音快捷键」。
3. 手机轻点画面，点顶部「Skydive → 开始监听」。看到 Mac 上的 Skydive 进入监听后，按住手机底部按钮，说一句「请用一句话介绍你自己」。
4. **松手停止送音。** 对话结束，再点「Skydive → 结束监听」。看一眼 Mac，确认监听已结束，再停止主机恢复原输入。需要中止正在执行的操作时，在 Skydive 点「停止」。

<p align="center">
  <img src="shared/guide/step-4.png" width="365" alt="在新手引导打开辅助功能、打开 Skydive">
  <img src="shared/guide/access.png" width="365" alt="主机设置中的监听、点击、自动切换输入开关和系统设置入口">
</p>

## 横屏看细节，轻点操控桌面

<p align="center"><img src="assets/landscape.png" width="720" alt="横屏时工具栏收起，说话按钮常驻底部中央"></p>

<p align="center"><img src="assets/controls.png" width="720" alt="轻点画面后可以打开 Skydive 菜单、操控、全景和断开"></p>

- **看全屏** · 横过手机或点旋转按钮。工具栏自动收起，底部保留说话按钮。观看时轻点画面可调出工具栏。
- **看细节** · 双击放大或还原，也可以双指缩放。放大后拖动查看局部，点「全景」回到完整桌面。
- **操作 Mac** · 打开主机「设置 → 允许已配对手机点击共享屏幕」，确认已允许辅助功能。手机点「操控」，画面稳定后轻点目标，相当于鼠标左键单击。完成后点「退出操控」。每次新连接都从观看模式开始。

## 出门前检查一次

1. 让 Mac 接上电源、保持唤醒，确认主机正在运行。手机关闭 Wi-Fi，用蜂窝网络点「连接 Mac」试一次。
2. 如果希望在 Mac 锁屏后也能登录，点主机「远程登录 → 打开共享设置」。在 macOS「通用 → 共享」开启 [屏幕共享](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac)，访问范围选「仅这些用户」，添加自己的 Mac 账户。将访问限制在可信网络内。
3. Mac 锁屏后，手机再次连接。Android 点「在 App 内登录 Mac」。核对主机名，使用当前 Mac 用户登录。解锁后自动切回高清。多屏时可切换视图，断开可能使 Mac 重新锁屏。
4. 如果提示需要其他认证方式，用[其他查看器](mac/README.zh-CN.md#使用其他查看器)登录同一个 Mac 用户，再回来点「检查并重连」。

<p align="center"><img src="shared/guide/remote.png" width="410" alt="Mac 远程登录页，点打开共享设置，完成后重新检查"></p>

## 断线后怎么继续

<p align="center"><img src="shared/guide/offline.png" width="720" alt="断线后保留最后一帧，点重新连接继续观看，或返回首页"></p>

首次连接会留在首页，等画面准备好再进入播放器。观看时遇到网络中断，手机会停止送音，画面停在最后一帧，并显示「连接已断开」。点「重新连接」恢复实时画面，或点「返回首页」退出。

切到后台会停止串流。正常观看时回到前台，手机会尝试恢复连接。在断线页切到后台，再打开时会回到首页。Mac 锁屏或撤销授权时，手机会收起画面。锁屏后登录当前桌面即可继续，撤销授权后请在 Mac 重新添加这部手机。

## 常见问题

| 遇到的情况 | 下一步 |
| --- | --- |
| 在 Dock 找不到主机 | 点菜单栏右上角的双箭头，或从「应用程序」重新打开 Skydive Mobile |
| 手机显示 Mac 正忙 | 先断开另一部手机，稍等片刻再连接 |
| 一直等画面，或经常断线 | 核对 Mac 已唤醒、主机在运行、显示器仍连接。网络波动时先结束监听，停止主机，进入「设置 → 串流宽度」选 1280，再启动 |
| 请先连接 Tailscale 并启用 HTTPS | 在 Mac 上确认 Tailscale 已连接。若已显示 Connected，请[检查 HTTPS 与 Serve 支持](#在外面使用)，再点击「启动主机」 |
| 在家能看，出门连不上 | 两端确认 Tailscale 已连接。如果原来选的是「同一网络」，改用「外出 · Tailscale」启动主机并重新扫码 |
| 配对码过期或更换了网络地址 | Mac 重新点「添加手机」。Android 进「管理配对」，扫新码 |
| 测音时音量一直为零 | 在手机「图文教程」进入麦克风步骤，打开本机设置，允许麦克风。回到 App 后重新按住 |
| 主机找不到 Skydive Mobile Mic | 确认已安装麦克风组件，在新手引导第 4 步点击「重新检查」。仍未识别时，停止主机后选择「刷新音频服务」。刷新期间音频将短暂中断 |
| 画面正常，Skydive 听不到 | 依次核对主机「手机麦克风」、Mac 输入和 Skydive 输入。再确认 Skydive 已开启监听 |
| 监听状态未切换 | 确认 Skydive 正在运行，主机已获得辅助功能权限。核对全局快捷键，开始为 Option + 空格，结束为 Shift + Command + 句号 |

[回到首页](README.zh-CN.md) · [主机设置、屏幕共享与设备管理](mac/README.zh-CN.md)
