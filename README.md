# Skydive Mobile

**Skydive Mobile 是为 OpenAI [Skydive](https://learn.chatgpt.com/docs/features/skydive) 独立开发的移动伴侣，支持在 Android 手机上实时查看 Mac 桌面、远程单击与按住说话。**

[简体中文](README.md)　·　[English](ENGLISH.md)　·　[v0.4.3](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.3)　·　[MIT 开源许可](LICENSE)

## 获取应用

| 平台 | 从源码构建 | 下载安装包 |
| --- | --- | --- |
| macOS 14+ · Apple 芯片 | [构建 Mac 主机](#从源码构建) | [下载 Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) |
| Android 10+ | [构建 Android 客户端](#从源码构建) | [下载 Android APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) |
| iOS | — | **Coming soon** |

[首次安装与权限图解](GETTING_STARTED.md)　·　[Mac 主机指南](mac/README.md)　·　[版本说明与校验值](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.3)

## 让你的agent安装

在 Mac 上使用具备本机操作权限的智能助手。展开下方提示词，点击代码块右上角的复制按钮，将完整内容发送给你的 Agent。

<details>
<summary><strong>复制安装提示词 · Mac + Android</strong></summary>

```text
请直接在这台 Mac 和我的 Android 手机上安装并检查 Skydive Mobile。
   请执行安装，持续到两端都通过检查，或出现需要我本人处理的系统提示。
   遇到需要我操作的步骤，请告诉我设备、按钮和下一步，完成后继续。
1. 确认 Mac 使用 Apple 芯片且运行 macOS 14 或更高版本，手机运行 Android 10 或更高版本。
   检查已有安装、运行中的共享会话和可用空间。
   iOS 为 Coming soon。
2. 仅从以下地址获取同一正式版本的 Mac arm64 PKG 和 Android APK。
https://github.com/kisara115522/Skydive-Mobile/releases/latest
   对照 Release 公布的 SHA-256 核验两个文件，检查 APK 签名及安装包来源。
   校验失败时停止安装并说明原因。
3. 在 Mac 上运行 PKG，默认保留 Skydive Mobile Mic 组件。
   需要管理员授权时请我在系统弹窗中完成。
   若系统要求重开应用，重新打开主机后继续检查。
   安装完成后直接打开“应用程序”中的 Skydive Mobile，确认菜单栏图标、主机版本和虚拟麦克风状态。
   已有安装优先覆盖，保留配对和设置。
   中断共享、卸载或清除数据前请先征得我的同意。
4. 检查 ADB 和手机连接。
   缺少 ADB 时安装 Android SDK Platform-Tools。
   若手机未连接、离线或未授权，请提醒我使用支持数据传输的 USB 线连接并解锁手机，按需开启 USB 调试，核对并允许这台 Mac。
   等待连接后复查。
   多台设备在线时请我指定目标，排除模拟器。
5. 使用 adb -s <已确认的设备> install -r <已校验的APK路径> 安装。
   签名冲突时保留旧应用并说明选项。
   确认包名 io.github.kisara115522.diverelay、版本和启动状态。
   若我选择手动安装，请将已核验的 APK 传到手机，指引我安装并复查。
6. 分项核对录屏、本地网络、手机麦克风、Mac 辅助功能、虚拟麦克风及输入输出设置。
   外出访问再检查两端 Tailscale、MagicDNS 和 HTTPS，锁屏登录再检查系统屏幕共享。
   保留现有网络和音频配置。
   区分已授权、待授权和无法在当前环境验证的项目。
   只检查授权状态，不代我批准权限、不输入密码、不公开配对码。
7. 汇报两端版本、已完成项和待授权项。
   最后请明确提醒我打开 Mac「新手引导」和 Android「图文教程」，按应用引导亲自完成所需权限，执行「启动主机 → 添加手机 → 扫描配对码」，确认桌面画面并完成仅测音检查。
```

</details>

**简体中文与 English**　默认跟随系统语言。Mac 点击主机面板顶部的地球图标，Android 点击首页底部「语言」，即可切换界面、教程和登录页。两端可独立设置。

## 产品演示

<p align="center">
  <img src="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-zh.gif" width="288" alt="Android 连接 Mac、横屏操控、按住说话与断线重连的 24 秒演示">
  <br>
  <a href="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-zh.mp4"><strong>下载有声演示 · 24 秒 · MP4</strong></a>
</p>

## 移动工作空间

**实时桌面**　竖屏呈现完整画面，横屏自动收起工具栏。双击或双指缩放，拖动浏览局部细节。Mac 可选择共享显示器及画质。

**双向交互**　手机底部常驻语音按钮，按住传输语音，松开即停止送音。需要直接操作时，在主机授权后切换至「操控」，即可单击桌面目标。

**私网连接**　同一 Wi-Fi 下可直接配对。外出时，通过 Tailscale 在 Android 与 Mac 之间建立端到端加密连接。短时网络中断后保留最后一帧，支持原位重连。

## 首次连接

1. 在 Mac 安装 PKG，打开「应用程序 → Skydive Mobile」。通过新手引导允许屏幕录制。若 macOS 提示「退出并重新打开」，重开应用即可继续。菜单栏双箭头可随时打开主机面板。
2. 在 Android 安装 APK。两端接入同一 Wi-Fi，在 Mac 选择「同一网络」和「仅测音」，点击「启动主机 → 添加手机」。
3. 在手机选择「扫描配对码」，核对 Mac 地址后连接。完成一次配对，后续可通过「连接 Mac」直接访问。

<p align="center"><img src="shared/guide/add.png" height="380" alt="在 Mac 主机上添加手机">　<img src="assets/android.png" height="380" alt="Android 配对首页及图文教程入口"></p>

## Skydive 语音控制

安装时保留 **Skydive Mobile Mic** 组件。完成测音后，将主机切换至「手机麦克风」，将 Mac 与 Skydive 的输入设备设为 Skydive Mobile Mic。打开辅助功能权限，在主机设置中允许手机发送语音快捷键。

| 手机操作 | Mac 端行为 |
| --- | --- |
| 开始监听 | 发送一次 Option + 空格 |
| 按住说话 | 将语音传入虚拟麦克风，松开停止传输 |
| 结束监听 | 发送一次 Shift + Command + 句号 |

请核对 Mac 上的全局快捷键绑定。发送后以 Skydive 面板显示的监听状态为准，结束监听后再恢复原麦克风。

## 远程访问

外出前，在 Mac 与 Android 上登录同一 [Tailscale](https://tailscale.com/download) 账号，启用 MagicDNS 和 HTTPS，选择「外出 · Tailscale」完成配对，并保持 Mac 唤醒。

如需登录已锁定的 Mac，可在受信任的网络内为本人账户单独启用[系统屏幕共享](mac/README.md#锁屏后远程登录)。使用结束后，请同时关闭独立的屏幕共享会话。撤销配对会结束串流和内置登录授权，外部查看器需要单独断开。

## 从源码构建

在 Apple 芯片 Mac 上安装 [Xcode](https://developer.apple.com/xcode/) 和 [uv](https://docs.astral.sh/uv/getting-started/installation/)。Android 构建环境使用 JDK 21 与 Android SDK 37.0。

```sh
git clone --branch v0.4.3 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
(cd android && ./gradlew :app:assembleDebug)
```

Mac 安装包路径显示在构建日志末尾的 `Package` 行。Android 调试包位于 `android/app/build/outputs/apk/debug/app-debug.apk`。调试包与发布包使用不同签名，切换版本前请确认能够重新配对。

## 开源许可

项目自有代码采用 [MIT License](LICENSE)。第三方组件沿用各自的许可，详见[离线登录组件说明](shared/login/README.md)及 Mac 应用内的 ThirdPartyNotices.txt。
