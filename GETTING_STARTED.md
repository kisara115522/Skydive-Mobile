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

在两端[安装 Tailscale](https://tailscale.com/download)，使用同一用户连入同一私网。首次连接时允许添加 VPN 配置，让手机通过移动网络或其他 Wi-Fi 访问 Mac。确认两端均显示 Connected，再打开 Mac 主机上的「连接教程」。

**IP 直连**适用于官方 Tailscale 和自建 Headscale，无需开启 MagicDNS 或 Serve。两端使用同一用户连入同一个私网。在 Mac 选择「IP 直连」，留空自动识别，或手动填写 Mac 菜单栏 Tailscale 显示的本机 100.x IPv4。点击「启动主机 → 添加手机」，用手机重新扫码验证证书。确认私网内允许手机访问 Mac 的 TCP 8443 端口，连接前请在 Mac 上解锁。

**Tailscale 域名模式**支持内置锁屏登录。在 Mac 选择「Tailscale」。

1. 打开当前私网的 [DNS 控制台](https://login.tailscale.com/admin/dns)，开启 MagicDNS。
2. 在 HTTPS Certificates 下点击 Enable HTTPS 并确认。证书签发后，设备域名会出现在公开证书日志中。若设备名称包含隐私信息，请[先改名再启用 HTTPS](https://tailscale.com/docs/how-to/set-up-https-certificates)。
3. 返回应用启动主机。若仍提示启用 HTTPS，请核对当前账号和私网，并确认网络支持 [Serve](https://tailscale.com/docs/features/tailscale-serve)。使用 [Headscale](https://headscale.net/stable/about/features/) 时，点击「改用 IP 直连」。两种模式都使用 Mac 上的 [Tailscale 命令行工具](https://tailscale.com/docs/reference/tailscale-cli)。

<p align="center">
  <img src="shared/guide/tailscale.png" width="48%" alt="官方 Tailscale 设置及 DNS 控制台入口">
  <img src="shared/guide/direct.png" width="48%" alt="IP 直连和本机私网 IPv4 输入框">
</p>

若 macOS 询问是否允许 **RelayHost.app** 接收传入连接，请点「允许」。这是 Skydive Mobile 接收手机连接的组件。误选「拒绝」后，进入「系统设置 → 网络 → 防火墙 → 选项」，为 RelayHost 或 Skydive Mobile 选择「允许传入连接」。保持防火墙开启。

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

**语音模式。** 主机选择「手机麦克风」后，点手机上的波形按钮切换模式。按键语音按住说话、松开静音。实时语音点底部按钮开麦，再点一次关闭。切换语音模式、连接中断或切到后台都会停止送音。重新连接后需要手动开麦。

1. 在 Mac 的 [ChatGPT 桌面版](https://chatgpt.com/download/)登录，点头像旁的 [Skydive](https://learn.chatgpt.com/docs/features/skydive)。跟随提示允许 ChatGPT 录屏、控制 Mac 和使用麦克风，确认使用的输入设备是 Skydive Mobile Mic。
2. 在 Skydive Mobile 点「打开辅助功能」，在「系统设置 → 隐私与安全性 → 辅助功能」为 **Skydive Mobile** 打开开关。回到主机，打开「允许已配对手机打开 Skydive 和发送语音快捷键」。
3. 手机轻点画面，点顶部「Skydive → 开始监听」。看到 Mac 上的 Skydive 进入监听后，按住手机底部按钮，说一句「请用一句话介绍你自己」。
4. **松手停止送音。** 对话结束，再点「Skydive → 结束监听」。看一眼 Mac，确认监听已结束，再停止主机恢复原输入。需要中止正在执行的操作时，在 Skydive 点「停止」。

<p align="center">
  <img src="shared/guide/step-4.png" width="365" alt="在新手引导打开辅助功能、打开 Skydive">
  <img src="shared/guide/access.png" width="365" alt="主机设置中的监听、点击、自动切换输入开关和系统设置入口">
</p>

<p align="center"><img src="assets/mode.png" width="720" alt="已选择实时语音，点击底部「点击开麦」按钮开始传输。"></p>

## 横屏看细节，轻点操控桌面

<p align="center"><img src="assets/landscape.png" width="720" alt="横屏时工具栏收起，说话按钮常驻底部中央"></p>

<p align="center"><img src="assets/controls.png" width="720" alt="轻点画面后可以打开 Skydive 菜单、操控、全景和断开"></p>

- **看全屏** · 横过手机或点旋转按钮。工具栏自动收起，底部保留说话按钮。观看时轻点画面可调出工具栏。
- **看细节** · 双击放大或还原，也可以双指缩放。放大后拖动查看局部，点「全景」回到完整桌面。
- **虚拟鼠标。** 在 Mac 开启辅助功能和「允许已配对手机操控鼠标」。手机点「操控」，单指滑动移动指针，轻点在指针处单击，长按后滑动拖拽，松手放下。双指平移或缩放。点「退出操控」回到观看模式。

**截屏与录屏。** 在 Android 首页底部打开「截屏与录屏」，分别勾选已配对首页、远程桌面和 Mac 登录窗口，点击「保存」。允许截屏的页面在投屏或共享屏幕时也可能显示。

## 出门前检查一次

1. 让 Mac 接上电源、保持唤醒，确认主机正在运行。手机关闭 Wi-Fi，用蜂窝网络点「连接 Mac」试一次。
2. 如果希望在 Mac 锁屏后也能登录，点主机「远程登录 → 打开共享设置」。在 macOS「通用 → 共享」开启 [屏幕共享](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac)，访问范围选「仅这些用户」，添加自己的 Mac 账户。将访问限制在可信网络内。
3. Mac 锁屏后，手机再次连接。Android 点「在 App 内登录 Mac」。核对主机名，使用当前 Mac 用户登录。解锁后自动切回高清。多屏时可切换视图，断开可能使 Mac 重新锁屏。
4. 如果提示需要其他认证方式，用[其他查看器](mac/README.zh-CN.md#使用其他查看器)登录同一个 Mac 用户，再回来点「检查并重连」。

<p align="center"><img src="shared/guide/remote.png" width="410" alt="Mac 远程登录页，点打开共享设置，完成后重新检查"></p>

## 断线后怎么继续

<p align="center"><img src="assets/offline.png" width="720" alt="断线后保留最后一帧，点重新连接继续观看，或返回首页"></p>

首次连接会留在首页，等画面准备好再进入播放器。观看时遇到网络中断，手机会停止送音，画面停在最后一帧，并显示「连接已断开」。点「重新连接」恢复实时画面，或点「返回首页」退出。

切到后台会停止串流。正常观看时回到前台，手机会尝试恢复连接。在断线页切到后台，再打开时会回到首页。Mac 锁屏或撤销授权时，手机会收起画面。锁屏后登录当前桌面即可继续，撤销授权后请在 Mac 重新添加这部手机。

## 常见问题

| 遇到的情况 | 下一步 |
| --- | --- |
| 在 Dock 找不到主机 | 点菜单栏右上角的双箭头，或从「应用程序」重新打开 Skydive Mobile |
| 手机显示 Mac 正忙 | 先断开另一部手机，稍等片刻再连接 |
| 一直等画面，或经常断线 | 核对 Mac 已唤醒、主机在运行、显示器仍连接。网络波动时先结束监听，停止主机，进入「设置 → 串流宽度」选 1280，再启动 |
| Tailscale 已连接但没有 HTTPS 域名 | 选择 [IP 直连](#在外面使用)，或在当前私网中开启 MagicDNS 和 HTTPS Certificates |
| 在家能看，出门连不上 | 两端确认 Tailscale 已连接。如果原来选的是「同一网络」，改用「Tailscale」启动主机并重新扫码 |
| 配对码过期或更换了网络地址 | Mac 重新点「添加手机」。Android 进「管理配对」，扫新码 |
| 测音时音量一直为零 | 在手机「图文教程」进入麦克风步骤，打开本机设置，允许麦克风。回到 App 后重新按住 |
| 主机找不到 Skydive Mobile Mic | 确认已安装麦克风组件，在新手引导第 4 步点击「重新检查」。仍未识别时，停止主机后选择「刷新音频服务」。刷新期间音频将短暂中断 |
| 画面正常，Skydive 听不到 | 依次核对主机「手机麦克风」、Mac 输入和 Skydive 输入。再确认 Skydive 已开启监听 |
| 监听状态未切换 | 确认 Skydive 正在运行，主机已获得辅助功能权限。核对全局快捷键，开始为 Option + 空格，结束为 Shift + Command + 句号 |

## 权限与连接排查手册

<details>
<summary>安装时为什么要管理员密码？</summary>

PKG 会把应用放进「应用程序」。如保留 Skydive Mobile Mic，还会安装系统虚拟输入设备，供 Mac 应用接收手机语音。只看画面或测音时可点「自定」取消该组件。安装完成后直接打开应用。若提示无法验证开发者，先核对下载文件的 SHA-256，再到「隐私与安全性」查看安装选项。

</details>

<details>
<summary>屏幕录制 · 看桌面需要</summary>

用来把选中的显示器实时传给已配对手机。打开「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」，开启 Skydive Mobile。部分系统显示为「屏幕录制」。按系统提示重开应用，点「重新检查」。出现「屏幕录制已允许」后继续。找不到面板时点菜单栏双箭头。

</details>

<details>
<summary>同一网络 · 本地网络权限</summary>

让手机通过局域网连接 Mac。两端连接同一个可信 Wi-Fi，在 Mac 选「同一网络」。首次询问时点「允许」。若拒绝过，打开 Mac「隐私与安全性 → 本地网络」，开启 Skydive Mobile 或 RelayHost。若访客网络隔离设备，换用允许设备互访的 Wi-Fi。换了网络后在 Mac 重新启动主机并扫码。

</details>

<details>
<summary>外出使用 · 为什么提示添加 VPN？</summary>

Tailscale 使用系统 VPN 配置连接你的设备。需要跨网访问时，在两端安装 Tailscale，用同一用户加入同一私网，在系统提示时允许添加 VPN。确认两端显示 Connected。若设备等待批准，请联系网络管理员。只在同一 Wi-Fi 下使用时可选「同一网络」。

</details>

<details>
<summary>Tailscale 域名 · 开启 HTTPS</summary>

需要内置锁屏登录时，选 Tailscale 域名模式。打开当前账号的 DNS 控制台，启用 MagicDNS，再到 HTTPS Certificates 点 Enable HTTPS。设备域名会写入公开证书日志，名称敏感时请先改名。返回 Mac 启动主机。若仍提示没有域名，核对当前私网和 Serve 授权，或改用 IP 直连。

</details>

<details>
<summary>IP 直连 · Tailscale 或 Headscale</summary>

适合未启用 MagicDNS 和自建 Headscale 的私网。两端使用同一用户。Mac 选「IP 直连」，地址留空；手填时从 Mac 菜单栏 Tailscale 复制本机的 100.x IPv4。启动主机后扫码，手机会核对证书。若连接超时，确认 Mac 已解锁、两端在线，并请管理员检查私网内手机到 Mac 的 TCP 8443 访问权限。无需在路由器上转发端口。

</details>

<details>
<summary>RelayHost.app 请求接收传入连接</summary>

RelayHost 是 Skydive Mobile 的连接组件。使用同一网络或 IP 直连时，点「允许」让手机连接。误选「拒绝」后，打开「系统设置 → 网络 → 防火墙 → 选项」，找到 RelayHost 或 Skydive Mobile，改为「允许传入连接」。保持防火墙开启。重新启动主机，手机扫码后应看到桌面。

</details>

<details>
<summary>未启动、端口占用或一直等待</summary>

「未启动」时先点「启动主机」。端口占用时检查是否开了第二个主机，停止重复的实例。若端口由其他应用使用，联系管理员确认。显示「等待手机连接」表示主机已就绪，此时点「添加手机」。若手机提示 Mac 正忙，先在正在观看的设备上点「断开」。

</details>

<details>
<summary>扫码、相册与剪贴板分别用来做什么？</summary>

相机用于识别 Mac 上的配对码。相册只需选择一张包含完整二维码的图片。粘贴时使用 Mac「复制配对链接」生成的完整内容，含一次性凭据。只通过私人渠道发给自己的手机。二维码 5 分钟内限用一次。若过期、证书变化或换了连接方式，请在 Mac 重新点「添加手机」。

</details>

<details>
<summary>手机麦克风 · 何时会传输语音？</summary>

麦克风授权用于测音和对话。仅测音会把语音送到主机检查电平。开启对话时，Mac 输入选 Skydive Mobile Mic，输出保留扬声器或耳机。按键模式松手即静音。实时模式需要点击开麦，再点一次关闭。断线或切到后台会停止传输。重连后需手动开麦。

</details>

<details>
<summary>Mac 找不到虚拟麦克风</summary>

确认安装 PKG 时保留了 Skydive Mobile Mic。若没有，请重新打开安装包，在「自定」勾选此组件。安装后回到第 4 步点「重新检查」。仍未出现时先结束监听、停止主机，再点「刷新音频服务」，声音会短暂停顿。确认在声音设置的输入列表中看到它。

</details>

<details>
<summary>辅助功能 · 快捷键与鼠标</summary>

允许 Skydive Mobile 向 Mac 发送快捷键或鼠标事件。只看画面可以跳过。在「系统设置 → 隐私与安全性 → 辅助功能」打开 Skydive Mobile。返回主机点「重新检查」，在「设置」分别打开需要的快捷键和鼠标开关。若操作无响应，检查 Mac 是否已解锁、应用是否更新以及当前共享屏幕。

</details>

<details>
<summary>Skydive 看不到画面或听不到声音</summary>

在 ChatGPT 桌面版登录并打开 Skydive。按功能授权 ChatGPT 使用录屏、麦克风及辅助功能，分别用于理解画面、接收语音和操作 Mac。确认 Skydive 的输入为 Skydive Mobile Mic。按键静音与结束监听是两个操作，结束后检查 Mac 上的监听状态。

</details>

<details>
<summary>鼠标拖不动或看不清文字</summary>

确认两端已更新，Mac 上开启辅助功能及鼠标开关。先将语音静音，点「操控」，滑动定位，停住长按后再滑动。退出操控后可双击放大。细字模糊时，停止主机，将「设置 → 串流宽度」调到 2560 或 3024，再启动主机。若手机解码失败，降到 1280 重试。

</details>

<details>
<summary>连接一直失败或画面消失</summary>

确认 Mac 唤醒、主机已启动、显示器仍连接。检查两端是否选对 Wi-Fi 或私网。切换网络模式后重新扫码。画面卡住时先点「重新连接」。锁屏或撤销配对后画面会收起，请解锁或重新配对。网络波动时先恢复低画质，再检查传输。

</details>

<details>
<summary>屏幕共享 · 仅锁屏登录需要</summary>

屏幕共享允许用 Mac 账户远程登录。使用 Tailscale 域名模式完成配对，打开「系统设置 → 通用 → 共享 → 屏幕共享」，选择「仅这些用户」，只添加自己的 Mac 账户。保持 Mac 唤醒并限制在可信网络。测试时手机关闭 Wi-Fi，在移动网络下确认能连接。IP 直连和同一网络模式请先在 Mac 本机解锁。

</details>

<details>
<summary>登录后再次锁屏、需要其他验证</summary>

选择正在运行 Skydive 的用户和当前桌面。观看期间保持 App 在前台。切到后台或断开连接会结束内置登录通道，系统可能再次锁屏。若提示使用其他验证方式，可用受信任的外部查看器登录，再回到 App「检查并重连」。使用完毕请单独断开外部查看器。

</details>

[回到首页](README.zh-CN.md) · [主机设置、屏幕共享与设备管理](mac/README.zh-CN.md)
