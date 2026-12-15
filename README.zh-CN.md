# Skydive Mobile

**Skydive Mobile 是为 OpenAI [Skydive](https://learn.chatgpt.com/docs/features/skydive) 独立开发的移动伴侣，支持在 Android 手机上实时查看 Mac 桌面、远程单击与按住说话。**

[English](README.md)　·　**简体中文**　·　[v0.4.3](RELEASE_NOTES.zh-CN.md)　·　[MIT 开源许可](LICENSE)

## 获取应用

请安装同一版本的 Mac 主机和 Android 客户端，或从源码构建两端应用。

| 平台 | 从源码构建 | 下载安装包 |
| --- | --- | --- |
| macOS 14+ · Apple 芯片 | [构建 Mac 主机](#从源码构建) | [下载 Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) |
| Android 10+ | [构建 Android 客户端](#从源码构建) | [下载 Android APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) |
| iOS | — | **Coming soon** |

[首次安装与权限图解](GETTING_STARTED.md)　·　[Mac 主机指南](mac/README.zh-CN.md)　·　[版本说明与校验值](RELEASE_NOTES.zh-CN.md#验证下载文件)

## 让你的agent安装

将下面的提示词复制给能操作这台 Mac 的 Agent。[查看完整安装流程](install/zh.md)

```text
请读取以下指南，在我的 Mac 和 Android 手机上安装并验证 Skydive Mobile。
https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/install/zh.md
```

**切换语言**　默认跟随系统语言。Mac 点击主机面板顶部的地球图标，Android 点击首页底部「语言」，即可切换界面、教程和登录页。两端可独立设置。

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
2. 在 Android 安装 APK。两端接入同一 Wi-Fi，在 Mac 选择「同一网络」、共享屏幕和「仅测音」，点击「启动主机 → 添加手机」。
3. 在手机选择「扫描配对码」，核对 Mac 地址后连接。每个配对码仅限使用一次，5 分钟内有效。完成配对后可通过「连接 Mac」直接访问。

<p align="center"><img src="shared/guide/add.png" height="380" alt="在 Mac 主机上添加手机">　<img src="assets/android.png" height="380" alt="Android 配对首页及图文教程入口"></p>

## Skydive 语音控制

安装时保留 **Skydive Mobile Mic** 组件。先在竖屏下按住「按住测音」，观察电平变化。停止主机，选择「手机麦克风」后再次启动。点击「将 Mac 声音输入切换到手机」，确认 Skydive 的输入设备为 Skydive Mobile Mic，输出保留扬声器或耳机。打开辅助功能权限，在主机设置中允许手机发送语音快捷键。

| 手机操作 | Mac 端行为 |
| --- | --- |
| 开始监听 | 发送一次 Option + 空格 |
| 按住说话 | 将语音传入虚拟麦克风，松开停止传输 |
| 结束监听 | 发送一次 Shift + Command + 句号 |

请核对 Mac 上的全局快捷键绑定。发送后以 Skydive 面板显示的监听状态为准，结束监听后再恢复原麦克风。

## 远程访问

外出前，在 Mac 与 Android 上登录同一 [Tailscale](https://tailscale.com/download) 账号，启用 MagicDNS 和 HTTPS，选择「外出 · Tailscale」完成配对，并保持 Mac 唤醒。

如需登录已锁定的 Mac，可在受信任的网络内为本人账户单独启用[系统屏幕共享](mac/README.zh-CN.md#锁屏后远程登录)。解锁后自动切回高清。观看期间请保持连接，断开或切到后台可能使 Mac 重新锁屏。撤销配对会结束串流和内置登录授权，外部查看器需要单独断开。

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

项目自有代码采用 [MIT License](LICENSE)。第三方组件沿用各自的许可，详见[离线登录组件说明](shared/login/README.zh-CN.md)及 Mac 应用内的 ThirdPartyNotices.txt。
