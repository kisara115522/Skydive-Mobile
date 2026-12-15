# Mac 主机指南

[English](README.md) · **简体中文**

从菜单栏选择要共享的屏幕，管理已配对的手机，再把手机上的声音送给 Mac 上的 Skydive。

[回到项目首页](../README.zh-CN.md) · [首次连接图文教程](../GETTING_STARTED.md) · [锁屏后远程登录](#锁屏后远程登录) · [从源码构建](#从源码构建)

## 安装和打开

点击面板顶部的地球图标可选择「简体中文」「English」或「跟随系统」。

使用搭载 Apple 芯片、运行 macOS 14 或更高版本的 Mac。可[从源码构建](#从源码构建)，或[下载 Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Mac-arm64.pkg) 并[核对校验值](../RELEASE_NOTES.zh-CN.md#验证下载文件)。

主机启动时自动检测麦克风。若驱动已安装但尚未识别，请停止主机，在新手引导第 4 步选择「刷新音频服务」。确认后系统音频会短暂中断。

若 macOS 提示无法验证开发者，先核实文件来源与完整性。对自己构建或确认可信的安装包，可在「系统设置 → 隐私与安全性」下方点「仍要打开」。[查看 Apple 的打开说明](https://support.apple.com/zh-cn/102445)

1. 完整安装包包含菜单栏主机和 **Skydive Mobile Mic**。需要手机语音时，保留麦克风组件，按提示用管理员账户安装，完成后直接打开应用。只看桌面或测音时，可在「自定」取消勾选麦克风。
2. 打开「应用程序 → Skydive Mobile」，跟随「新手引导」允许屏幕录制，在系统设置里打开 Skydive Mobile。按提示重新打开应用，点「重新检查」。
3. 选连接方式和屏幕，手机声音先选「仅测音」。点「启动主机 → 添加手机」，在手机上扫描配对码。码在 5 分钟内有效，每部手机单独配对。
4. 关闭窗口，主机会继续待命。点菜单栏右上角的双箭头打开主机。绿点表示正在共享画面，橙点表示正在接收语音。

<p align="center">
  <img src="../shared/guide/host.png" width="365" alt="启动主机前选择网络、共享屏幕和手机声音">
  <img src="../shared/guide/add.png" width="365" alt="启动主机后点添加手机">
</p>

出现配置错误时，选择「查看图文教程」，即可打开对应的界面截图、权限说明及恢复步骤。

## 选网络和画质

**同一网络**适合在家使用。手机和 Mac 连到同一网络，在系统询问时允许本地网络访问。如果手机扫过旧码，网络地址变更后请重新配对。

**Tailscale 域名模式** 适合蜂窝网络、异地 Wi-Fi 和锁屏登录。先在两端[安装 Tailscale](https://tailscale.com/download)，用同一账号连接，打开 [DNS 控制台](https://login.tailscale.com/admin/dns) 启用 MagicDNS 和 HTTPS Certificates。Mac 端需要 [Tailscale 命令行工具](https://tailscale.com/docs/reference/tailscale-cli)。主机使用私网 HTTPS 端口 8443。提示端口占用时，检查菜单栏是否已经启动了另一份主机。

**IP 直连**适用于官方 Tailscale 和自建 Headscale，无需开启 MagicDNS 或 Serve。两端使用同一用户连入同一个私网。在 Mac 选择「IP 直连」，留空自动识别，或手动填写 Mac 菜单栏 Tailscale 显示的本机 100.x IPv4。点击「启动主机 → 添加手机」，用手机重新扫码验证证书。确认私网内允许手机访问 Mac 的 TCP 8443 端口，连接前请在 Mac 上解锁。

若 macOS 询问是否允许 **RelayHost.app** 接收传入连接，请点「允许」。这是 Skydive Mobile 接收手机连接的组件。误选「拒绝」后，进入「系统设置 → 网络 → 防火墙 → 选项」，为 RelayHost 或 Skydive Mobile 选择「允许传入连接」。保持防火墙开启。

**切屏或调画质**时，先结束监听，点「停止主机」。在「主机 → 共享屏幕」选择显示器，在「设置 → 串流宽度」选择画质，再启动主机。

| 串流宽度 | 目标码率 | 使用场景 |
| --- | --- | --- |
| 1280 · 省流 | 6 Mbps | 手机流量、网络波动 |
| 1920 · 标准 | 12 Mbps | 日常看桌面和操作 |
| 2560 · 高清 | 22 Mbps | 小字与图表 |
| 3024 · 超清 | 32 Mbps | 网络良好时查看桌面细节 |

如果手机显示「连接已断开」，屏幕会停在最后一帧。点「重新连接」恢复实时画面，或点「返回首页」。主动切到后台会停止串流。正常观看时回到前台，手机会尝试恢复连接。在断线页切到后台，再打开时会回到首页。Mac 锁屏或撤销授权后，手机会收起画面。

## 开启语音和操控

<p align="center">
  <img src="../shared/guide/mic.png" width="365" alt="手机麦克风模式和切换 Mac 输入按钮">
  <img src="../shared/guide/access.png" width="365" alt="设置页面中的权限和自动启动选项">
</p>

| 需要的功能 | 在哪里打开 |
| --- | --- |
| 共享桌面 | 「设置 → 屏幕录制 → 系统设置」，在隐私与安全性中打开 Skydive Mobile |
| 接收手机语音 | 停止主机，选「手机麦克风」后启动，点「将 Mac 声音输入切换到手机」 |
| 从手机开启或结束监听 | 允许已配对手机发送语音快捷键，点「辅助功能」旁的「系统设置」，为 Skydive Mobile 打开开关 |
| 虚拟鼠标 | 开启辅助功能和「允许已配对手机操控鼠标」 |
| 登录后自动待命 | 打开「登录时启动」并启动主机。如果系统提示需要批准，在「登录项」中允许 Skydive Mobile |
| 主机启动时打开面板 | 打开「主机启动时打开 Skydive」，准备说话时再开始监听 |

第一次使用语音，先在 Mac 登录 [ChatGPT](https://chatgpt.com/download/)，从头像旁打开 [Skydive](https://learn.chatgpt.com/docs/features/skydive)，按提示为它允许录屏、操作 Mac 和使用麦克风。确认 Mac 和 Skydive 的输入都选中 **Skydive Mobile Mic**，输出保留平时的扬声器或耳机。

**虚拟鼠标。** 在 Mac 开启辅助功能和「允许已配对手机操控鼠标」。在手机上选择「操控」，单指滑动移动指针，轻触在指针处单击，长按并滑动即可拖拽。双指平移或缩放。选择「退出操控」返回观看模式。

### 在手机上说话

**语音模式。** 在 Mac 上选择「手机麦克风」，通过手机上的波形按钮切换语音模式。按键语音按住说话、松开静音。实时语音下，选择「开启麦克风」持续传输语音，轻触红色按钮即可静音。语音控件位于桌面画面下方。每次连接默认静音。

1. 手机轻点画面，点「Skydive → 开始监听」。主机将发送一次 Option + 空格。
2. 看到面板进入监听状态，按住手机底部按钮说话，松开停止送音。
3. 点「Skydive → 结束监听」，看一眼 Mac 上的麦克风状态。需要手动结束时，请在 Skydive 面板确认监听状态并结束语音。要取消正在执行的操作，点 Skydive 的「停止」。
4. 确认监听结束后，点击「停止主机」。可选择恢复原输入，也可保留手机麦克风，稍后在「设置」中点击「恢复原输入」。

主机使用两组固定全局快捷键。开始监听发送 **⌥ 空格**，结束监听发送 **⇧⌘.**（Shift + Command + 句号）。每次操作发送一次。请先核对 Mac 快捷键绑定，以 Skydive 面板显示的监听状态为准。

**自动切换输入**会影响其他使用系统默认输入的应用。开启「手机麦克风模式下自动切换 Mac 输入」前，先检查其他通话和录音应用。只想查看音量时选「仅测音」，只看桌面时选「关闭音频」。

## 锁屏后远程登录

提前在 Mac 旁完成一次设置。使用 Tailscale 方式配对，让 Mac 保持唤醒、当前用户保持登录。重启后先在 Mac 完成首次解锁。

1. 在主机点「远程登录 → 打开共享设置」。系统里要打开的是「通用 → 共享 → [屏幕共享](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac)」。
2. 点屏幕共享旁的信息按钮，访问范围选「仅这些用户」，只添加自己的 Mac 账户。保留 Mac 账户认证，并将屏幕共享限制在可信网络内。让公网端口转发和通用 VNC 密码保持关闭。
3. 回到主机点「重新检查」。出门前把手机切到蜂窝网络，确认能连接。
4. Mac 锁屏时，手机会收起画面并停止送音。点「连接 Mac」或「检查并重连」。Android 选「在 App 内登录 Mac」。
5. 核对主机名称后，使用运行 Skydive 的 Mac 账户登录，选择当前桌面。若仍显示锁屏窗口，在共享画面上完成解锁。解锁后会自动切回高清，也可手动点「切回高清」。

<p align="center"><img src="../shared/guide/remote.png" width="410" alt="从远程登录页面打开系统共享设置，再点重新检查"></p>

回到高清画面后，屏幕共享保留只读连接。观看期间请保持连接，断开或切到后台可能使 Mac 重新锁屏。重连从静音开始。

### 使用其他查看器

如果手机提示需要其他认证方式，可以通过已保存的远程桌面连接进入 Mac。

- **Android** · 点「其他查看器」，选择已安装的 [AVNC](https://f-droid.org/packages/com.gaurav.avnc/) 或 [bVNC](https://play.google.com/store/apps/details?id=com.iiordanov.freebVNC)。手动设置时复制主机名，使用端口 5900，选择支持 Mac 用户认证的查看器。

登录原来的桌面后，返回 Skydive Mobile，按需点「检查并重连」。若登录页加载超时，先确认两端均已更新，再点「检查并重连」。

## 管理已配对的手机

主机运行时打开「手机」，可以查看已配对设备、添加另一部手机或撤销指定设备。丢失手机时，在 Mac 撤销对应设备，对应串流和内置登录授权将结束。外部查看器的连接需要单独关闭。「撤销全部配对」会让所有手机下次连接时重新扫码。

手机上的「忘记此 Mac」只清理这部手机的记录。换手机观看时，在原来的手机点「断开」即可。

## 从源码构建

使用 [应用源码分支](https://github.com/kisara115522/Skydive-Mobile/tree/v0.4.5)、[Xcode](https://developer.apple.com/xcode/) 和 [uv](https://docs.astral.sh/uv/getting-started/installation/)。

```sh
git clone --branch v0.4.5 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
```

脚本按锁文件准备 Python 3.13 环境，在独立的 `.build/macos.*` 目录生成 PKG。安装路径为 `/Applications/Skydive Mobile.app`，虚拟音频设备位于 `/Library/Audio/Plug-Ins/HAL/SkydiveMobileMic.driver`。

<details>
<summary>签名、打包和本地验证</summary>

需要 DMG 时，在应用源码分支运行 `python3 mac/DiskImage.py "完整安装包的路径.pkg"`。磁盘映像会放在 PKG 旁边，内含安装器和单文件离线图文教程。

本地构建可用 `APP_SIGN_ID` 指定应用签名身份。准备分发时，按 [Apple 公证指南](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) 准备 Developer ID Application、Developer ID Installer 和公证配置，分别通过 `APP_SIGN_ID`、`PKG_SIGN_ID`、`NOTARY_PROFILE` 传入。

构建过程会运行主机单测、独立 HAL 驱动回环、签名检查、配对码轮换和安装选项检查。设备上的语音测试见[第一次对话](../GETTING_STARTED.md#让-skydive-听见你)。

</details>

<details>
<summary>命令行主机和调试选项</summary>

先停止菜单栏主机，再在仓库根目录运行下列命令。需要手机上的 Skydive 菜单和桌面点击时，使用菜单栏主机。

```sh
./run.sh --list
./run.sh --tailnet --audio meter
```

| 选项 | 用途 |
| --- | --- |
| `--lan` 或 `--lan 192.168.1.2` | 同一网络下自动选址或指定局域网地址 |
| `--tailnet --standby` | 只接受已配对的手机 |
| `--display 2` | 使用 `--list` 列出的显示器编号 |
| `--width 1280 --mbps 6` | 调整视频宽度和目标码率 |
| `--audio off`、`meter`、`mobile`、`blackhole` | 仅观看、仅测音、内置麦克风或 BlackHole 2ch |
| `--hostname mac.example.org --bind <LAN_IP> --cert <chain.pem> --key <private.key>` | 使用自己的 HTTPS 证书和主机名 |
| `--revoke-all` | 撤销全部手机的配对授权 |

Android USB 调试时，先用 `adb reverse tcp:8443 tcp:8443` 转发端口，再启动 `./run.sh --usb --audio meter`。完成后用 Ctrl+C 停止主机，并运行 `adb reverse --remove tcp:8443` 关闭转发。

主机用 ScreenCaptureKit 和 VideoToolbox 采集、编码画面，通过安全 WebSocket 传输 H.264 和 48 kHz 单声道音频。虚拟设备使用内存回环。Mac 的配对公钥和局域网证书位于 `~/Library/Application Support/Skydive Mobile/`，请将这个目录保存在本机。

</details>
