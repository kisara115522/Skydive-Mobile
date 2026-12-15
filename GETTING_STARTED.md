# Skydive Mobile 安装与配置指南

[English](GETTING_STARTED.en.md) · **简体中文**

[选择安装方式](README.zh-CN.md#获取应用) · [验证下载文件](RELEASE_NOTES.zh-CN.md#验证下载文件) · [在外面使用](#在外面使用) · [语音设置](#让-skydive-听见你) · [常见问题](#常见问题)

完成前三步即可查看 Mac 桌面。第 4、5 步介绍语音输入与 Skydive 控制。可随时从 Mac「新手引导」或手机「图文教程」访问配置说明。

<p align="center"><img src="assets/tutorial.png" height="385" alt="手机图文教程，点左上角目录可直达每一步"></p>

**切换语言**　两端默认跟随系统语言。Mac 点击面板顶部的地球图标，Android 点击首页底部「语言」，选择「简体中文」「English」或「跟随系统」。

## 1　安装与屏幕录制授权

**Mac** · 双击 PKG 启动安装程序。如需语音输入，请保留 **Skydive Mobile Mic** 组件。仅查看桌面或测试输入电平时，可在「自定」中取消该组件。安装完成后即可启动应用。

若 macOS 提示无法验证开发者，先核实文件来源与完整性。对自己构建或确认可信的安装包，可在「系统设置 → 隐私与安全性」下方点「仍要打开」。[查看 Apple 的打开说明](https://support.apple.com/zh-cn/102445)

**Android** · 打开 APK，点「安装」。遇到安装来源提示，在系统设置中为下载这个文件的浏览器或文件管理器开启「允许来自此来源」，安装后可关闭。[查看 Android 安装说明](https://support.google.com/android/answer/9457058?hl=zh-Hans)

**iOS · Coming soon**

1. 打开「应用程序 → Skydive Mobile」，点「允许屏幕录制」。
2. 在「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」打开 **Skydive Mobile**。部分系统显示为「屏幕录制」。[查看 Apple 的录屏设置说明](https://support.apple.com/guide/mac-help/control-access-screen-system-audio-recording-mchld6aa7d23/mac)
3. 按系统提示重新打开应用，选择「重新检查」。确认屏幕录制权限已启用。关闭窗口后，可通过菜单栏双箭头重新打开主机面板。

<p align="center"><img src="shared/guide/step-0.png" width="410" alt="Mac 新手引导第一步，允许屏幕录制和重新检查"></p>

## 2　选择连接方式与显示器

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

选择要共享的显示器和「仅测音」，点击「启动主机」。出现「等待手机连接」后，选择「添加手机」。多显示器环境下，请选择运行 Skydive 的显示器。

<p align="center">
  <img src="shared/guide/host.png" width="365" alt="Mac 主机选择同一网络、共享屏幕和仅测音，点启动主机">
  <img src="shared/guide/add.png" width="365" alt="Mac 主机启动后点添加手机">
</p>

## 3　手机配对

在 Mac 上保持配对码窗口打开。在手机上启动 **Skydive Mobile**，扫描本机生成的二维码。下图为配对界面示例。

<p align="center">
  <img src="shared/guide/pair.png" height="315" alt="Mac 上的配对码示例，每个码仅限一次，五分钟内有效">
  <img src="assets/android.png" height="315" alt="Android 首页，点扫描配对码">
</p>

- **扫码配对**　选择「扫描配对码」，核对 Mac 地址后点击「连接」。扫码由 Google Play 服务提供。若设备未安装该服务，可使用图片或链接配对。
- **图片配对**　将仅包含一个完整配对码的截图发送至本人的手机。选择「从相册识别」并核对主机地址。
- **链接配对**　在 Mac 上选择「复制配对链接」，通过私人渠道发送至本人的手机。复制完整链接后，在应用中选择「粘贴链接」。

配对码有效期为 5 分钟，限用一次。过期后，请在 Mac 上重新选择「添加手机」。请妥善保管配对码和链接。

**显示 Mac 桌面即表示配对成功。** 后续可直接选择「连接 Mac」。每台 Mac 支持配对多部手机，每次允许一部手机访问。切换设备前，请先断开当前连接。

## 让 Skydive 听见你

### 4　测试麦克风并配置音频输入

1. 轻触「按住测音」并允许访问麦克风。再次按住按钮进行语音测试，确认按钮上的输入电平随声音变化。
2. 在 Mac 新手引导中依次选择「停止主机，准备切换」和「使用手机麦克风启动主机」。也可在主机面板停止主机，将声音模式设为「手机麦克风」后重新启动。
3. 在引导里点「切换 Mac 输入」，或在主机页点「将 Mac 声音输入切换到手机」。打开「声音设置」，确认**输入选 Skydive Mobile Mic，输出保留扬声器或耳机**。
4. 手机点「重新连接」或在首页选择「连接 Mac」。底部会显示「按住说话」。

<p align="center"><img src="shared/guide/mic.png" width="410" alt="主机选择手机麦克风模式，使用切换输入按钮"></p>

### 5　启动语音对话

**语音模式。** 在 Mac 上选择「手机麦克风」，通过手机上的波形按钮切换语音模式。按键语音按住说话、松开静音。实时语音下，选择「开启麦克风」持续传输语音，轻触红色按钮即可静音。语音控件位于桌面画面下方。每次连接默认静音。

1. 在 Mac 的 [ChatGPT 桌面版](https://chatgpt.com/download/)登录，点头像旁的 [Skydive](https://learn.chatgpt.com/docs/features/skydive)。跟随提示允许 ChatGPT 录屏、控制 Mac 和使用麦克风，确认使用的输入设备是 Skydive Mobile Mic。
2. 在 Skydive Mobile 点「打开辅助功能」，在「系统设置 → 隐私与安全性 → 辅助功能」为 **Skydive Mobile** 打开开关。回到主机，打开「允许已配对手机打开 Skydive 和发送语音快捷键」。
3. 轻触桌面显示工具栏，选择「Skydive → 开始监听」。确认 Skydive 已进入监听状态后，使用底部语音按钮开始对话。
4. 松开按键或关闭实时语音即可静音。结束对话时，请选择「Skydive → 结束监听」。确认 Mac 已停止监听后，再停止主机并恢复原输入。若需中止当前任务，请在 Skydive 中选择「停止」。

<p align="center">
  <img src="shared/guide/step-4.png" width="365" alt="在新手引导打开辅助功能、打开 Skydive">
  <img src="shared/guide/access.png" width="365" alt="主机设置中的监听、点击、自动切换输入开关和系统设置入口">
</p>

<p align="center"><img src="assets/mode.png" width="720" alt="选择实时语音模式后，轻触「开启麦克风」开始传输。"></p>

## 画面缩放与虚拟鼠标

<p align="center"><img src="assets/landscape.png" width="720" alt="横屏时工具栏收起，说话按钮常驻底部中央"></p>

<p align="center"><img src="assets/controls.png" width="720" alt="轻点画面后可以打开 Skydive 菜单、操控、全景和断开"></p>

- **看全屏** · 横过手机或点旋转按钮。工具栏自动收起，底部保留说话按钮。观看时轻点画面可调出工具栏。
- **看细节** · 双击放大或还原，也可以双指缩放。放大后拖动查看局部，点「全景」回到完整桌面。
- **虚拟鼠标。** 在 Mac 开启辅助功能和「允许已配对手机操控鼠标」。在手机上选择「操控」，单指滑动移动指针，轻触在指针处单击，长按并滑动即可拖拽。双指平移或缩放。选择「退出操控」返回观看模式。

**截屏与录屏。** 在 Android 首页底部打开「截屏与录屏」，分别勾选已配对首页、远程桌面和 Mac 登录窗口，点击「保存」。允许截屏的页面在投屏或共享屏幕时也可能显示。

## 远程访问验证

1. 让 Mac 接上电源、保持唤醒，确认主机正在运行。手机关闭 Wi-Fi，用蜂窝网络选择「连接 Mac」验证远程访问。
2. 如果希望在 Mac 锁屏后也能登录，点主机「远程登录 → 打开共享设置」。在 macOS「通用 → 共享」开启 [屏幕共享](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac)，访问范围选「仅这些用户」，添加自己的 Mac 账户。将访问限制在可信网络内。
3. Mac 锁屏后，手机再次连接。Android 点「在 App 内登录 Mac」。核对主机名，使用当前 Mac 用户登录。解锁后自动切回高清。多屏时可切换视图，断开可能使 Mac 重新锁屏。
4. 如果提示需要其他认证方式，用[其他查看器](mac/README.zh-CN.md#使用其他查看器)登录同一个 Mac 用户，再回来点「检查并重连」。

<p align="center"><img src="shared/guide/remote.png" width="410" alt="Mac 远程登录页，点打开共享设置，完成后重新检查"></p>

## 中断与重连

<p align="center"><img src="assets/offline.png" width="720" alt="断线后保留最后一帧，点重新连接继续观看，或返回首页"></p>

首次连接在画面就绪后进入播放器。网络中断时，播放器停止传输语音并保留最后一帧。选择「重新连接」恢复串流，或选择「返回首页」退出。

应用转入后台时停止串流。返回前台后，应用会尝试恢复正常播放中的连接。若离开时已处于断线状态，返回后将显示首页。Mac 锁屏或撤销配对后，手机会清除画面。

## 常见问题

**错误排查。** 选择错误提示中的「查看图文教程」，可直接打开对应的处理步骤和界面截图。关闭教程即可返回应用。网络中断后，播放器保留最后一帧及「重新连接」入口。

<p align="center">
  <img src="assets/offline.png" width="48%" alt="连接中断时可查看图文教程或重新连接">
  <img src="assets/guide.png" width="48%" alt="图文教程直接显示连接恢复说明">
</p>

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
<summary>安装授权与管理员验证</summary>

安装程序需经管理员授权，才能将应用安装至「应用程序」目录并添加可选的虚拟音频输入。仅查看桌面或测试电平时，可在「自定」中取消 Skydive Mobile Mic 组件。安装完成后即可启动应用。

</details>

<details>
<summary>共享显示器与屏幕录制权限</summary>

屏幕录制权限用于将指定显示器的画面传输至已配对的手机。前往「系统设置 → 隐私与安全性 → 屏幕与系统音频录制」，启用 Skydive Mobile。部分系统将此项目显示为「屏幕录制」。按提示重新打开应用并选择「重新检查」。

</details>

<details>
<summary>同一网络 · 本地网络权限</summary>

本地网络权限允许手机通过局域网连接 Mac。两端接入同一可信 Wi-Fi 后，在 Mac 选择「同一网络」。若已拒绝授权，请前往「隐私与安全性 → 本地网络」，启用列表中的 Skydive Mobile 或 RelayHost。访客网络可能限制设备互访，更换网络后请重启主机并重新配对。

</details>

<details>
<summary>远程访问与 VPN 配置</summary>

Tailscale 使用 VPN 配置在不同网络之间建立设备连接。两端安装 Tailscale 并使用同一用户加入同一私网，按提示允许添加 VPN。确认两端均显示 Connected。若设备处于待审批状态，请联系网络管理员。

</details>

<details>
<summary>Tailscale 域名 · 开启 HTTPS</summary>

内置锁屏登录使用 Tailscale 域名模式。打开当前账号的 DNS 控制台，启用 MagicDNS，再选择 HTTPS Certificates → Enable HTTPS。签发证书后，设备域名将写入公开证书日志。如名称包含敏感信息，请先更名。若仍无法获取域名，请核对当前私网和 Serve 授权，或选择 IP 直连。

</details>

<details>
<summary>IP 直连 · Tailscale 或 Headscale</summary>

两端使用同一用户连接 Tailscale 或 Headscale 私网。Mac 选择「IP 直连」，保留自动识别或填写本机 Tailscale IPv4。启动主机后在手机重新扫码。地址变化后需重新配对。连接超时时，请确认 Mac 已解锁且两端在线，并检查私网内手机至 Mac 的 TCP 8443 访问权限。

</details>

<details>
<summary>RelayHost.app 请求接收传入连接</summary>

RelayHost 是 Skydive Mobile 的手机连接组件。使用同一网络或 IP 直连时，请允许传入连接。若曾选择「拒绝」，请打开「系统设置 → 网络 → 防火墙 → 选项」，将 RelayHost 或 Skydive Mobile 设为「允许传入连接」。保持防火墙开启，重新启动主机并配对。

</details>

<details>
<summary>主机启动与端口占用</summary>

主机未启动时，请选择「启动主机」。如端口已被占用，请检查是否重复运行主机。若端口由其他服务使用，请联系管理员。显示「等待手机连接」后，选择「添加手机」。若提示 Mac 正忙，请断开当前正在观看的设备。

</details>

<details>
<summary>配对码无效或扫描失败</summary>

使用相机扫描 Mac 上的配对码，或在系统照片选择器中选取一张含完整二维码的截图。使用链接时，请在 Mac 上选择「复制配对链接」，通过私人渠道发送至本人的手机。若配对码已过期，或地址、证书、连接方式发生变化，请重新选择「添加手机」。

</details>

<details>
<summary>麦克风权限与语音模式</summary>

麦克风权限用于测试输入电平和传输语音。「仅测音」将声音传至主机以检测电平。对话时，Mac 输入选择 Skydive Mobile Mic，输出保留扬声器或耳机。按键模式下松开即静音。实时模式下，轻触「开启麦克风」启动语音，再次轻触静音。断线或应用转入后台时停止传输。恢复连接后需手动开启麦克风。

</details>

<details>
<summary>虚拟麦克风未识别</summary>

确认安装时已选择 Skydive Mobile Mic。若未安装，请重新运行 PKG，在「自定」中勾选该组件。安装后返回 Mac 新手引导第 4 步，选择「重新检查」。若仍未识别，请先结束监听并停止主机，再选择「刷新音频服务」。刷新期间系统音频将短暂中断。

</details>

<details>
<summary>语音快捷键和鼠标权限</summary>

辅助功能权限允许 Skydive Mobile 向 Mac 发送语音快捷键和鼠标操作。仅观看时无需开启。在「系统设置 → 隐私与安全性 → 辅助功能」中启用 Skydive Mobile，返回主机选择「重新检查」，再按需开启快捷键和鼠标控制。

</details>

<details>
<summary>Skydive 无法获取画面或语音</summary>

在 ChatGPT 桌面版登录并打开 Skydive。按功能授权 ChatGPT 使用录屏、麦克风及辅助功能，分别用于理解画面、接收语音和操作 Mac。确认 Skydive 的输入为 Skydive Mobile Mic。按键静音与结束监听是两个操作，结束后检查 Mac 上的监听状态。

</details>

<details>
<summary>虚拟鼠标未响应</summary>

请更新两端应用，在 Mac 开启辅助功能和鼠标控制权限。停止语音传输后，选择「操控」。单指滑动移动指针，长按后滑动可拖拽对象。退出操控后可双击放大画面。

</details>

<details>
<summary>画面异常或显示器不可用</summary>

请确认目标显示器已连接并处于唤醒状态。在 Mac 停止主机，重新选择显示器，将「设置 → 串流宽度」设为 1280。启动主机后，在手机上选择「重新连接」。画面稳定后可逐级提高画质。

</details>

<details>
<summary>连接失败或画面中断</summary>

请确认 Mac 处于唤醒状态、主机正在运行且显示器连接正常。检查两端的 Wi-Fi 或私网连接。切换连接方式后需重新配对。画面暂停时，选择「重新连接」即可恢复。Mac 锁屏或配对被撤销时，需先解锁或重新配对。

</details>

<details>
<summary>屏幕共享 · 仅锁屏登录需要</summary>

屏幕共享允许用 Mac 账户远程登录。使用 Tailscale 域名模式完成配对，打开「系统设置 → 通用 → 共享 → 屏幕共享」，选择「仅这些用户」，只添加自己的 Mac 账户。保持 Mac 唤醒并限制在可信网络。测试时手机关闭 Wi-Fi，在移动网络下确认能连接。IP 直连和同一网络模式请先在 Mac 本机解锁。

</details>

<details>
<summary>登录验证与自动锁屏</summary>

请确认 Mac 账户具有屏幕共享权限，选择当前桌面并保持应用在前台。登录组件加载失败时，请更新 Android System WebView 或 iOS 系统后重试。若需其他认证方式，可使用可信的外部查看器登录，随后返回应用选择「检查并重连」。离开应用或断开连接后，Mac 可能再次锁屏。

</details>

[回到首页](README.zh-CN.md) · [主机设置、屏幕共享与设备管理](mac/README.zh-CN.md) · [版本说明与校验值](RELEASE_NOTES.zh-CN.md)
