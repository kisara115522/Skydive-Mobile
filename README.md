# Skydive Mobile

Skydive Mobile 是为 OpenAI [Skydive](https://learn.chatgpt.com/docs/features/skydive) 独立开发的手机伴侣，让你用 iPhone 或 Android 实时查看 Mac 桌面、轻点操作，按住说话就能和 Skydive 对话。

## 选一种方式开始

| 设备 | ① [从源码构建](https://github.com/kisara115522/Skydive-Mobile/tree/feature/in-app-mac-login) | ② [从 Releases 安装](https://github.com/kisara115522/Skydive-Mobile/releases) |
| --- | --- | --- |
| Mac · Apple Silicon，macOS 14+ | 运行 `./mac/build.sh`，打开生成的 PKG | 打开 DMG，双击里面的 PKG |
| Android 10+ | 在 `android` 目录运行 `./gradlew :app:assembleDebug` | 在手机上打开 APK |
| iPhone · iOS 17+ | 在 Xcode 打开 `ios/DiveRelay.xcodeproj`，选中 iPhone 运行 | 用 Xcode 安装签名包含本机的开发版 IPA |

**装好 Mac 主机，再选一部手机。** 要使用图文教程、底部说话按钮和原地重连，请从 `feature/in-app-mac-login` 分支构建。首批安装包准备中，想现在体验可直接从源码构建。

<details>
<summary><strong>展开源码构建步骤</strong></summary>

在 Mac 装好 [Xcode](https://developer.apple.com/xcode/) 和 [uv](https://docs.astral.sh/uv/getting-started/installation/)，打开「终端」运行以下命令。

```sh
git clone --branch feature/in-app-mac-login https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
```

终端最后的 `Package` 行会显示安装包位置。双击这个 PKG，跟随安装器完成设置。

**Android** · 准备好 JDK 21 和 Android SDK 37.0，在仓库根目录运行以下命令。

```sh
(cd android && ./gradlew :app:assembleDebug)
```

将 `android/app/build/outputs/apk/debug/app-debug.apk` 传到手机，点开安装。

**iPhone** · 打开 `ios/DiveRelay.xcodeproj`，在 DiveRelay 的 Signing & Capabilities 中选自己的团队，接上 iPhone 并按 ⌘R。[查看签名与安装步骤](ios/README.md)

</details>

[跟着截图完成配对](GETTING_STARTED.md) · [English setup guide](ENGLISH.md) · [Mac 主机指南](mac/README.md) · [iPhone 安装与使用](ios/README.md)

## 第一次连接

1. **在 Mac 上选屏幕。** 打开 Skydive Mobile，跟随「新手引导」允许录屏。在家选「同一网络」，外出选「外出 · Tailscale」。
2. **拿起手机扫码。** Mac 点「启动主机 → 添加手机」。用手机上的 Skydive Mobile 扫码，看到桌面就配好了。下次点「连接 Mac」。
3. **和 Skydive 说话。** 先用「仅测音」看音量变化，再按[语音设置图解](GETTING_STARTED.md#让-skydive-听见你)切到手机麦克风。手机点「Skydive → 开始监听」，按住底部按钮说话。

<p align="center">
  <img src="assets/android.png" height="374" alt="Android 扫描配对码和图文教程入口">
  &nbsp;&nbsp;
  <img src="assets/iphone.png" height="374" alt="iPhone 扫码配对和图文教程入口">
</p>

## 横过手机，把桌面看清楚

横屏时工具栏自动收起，半透明的说话按钮留在底部中央。双击放大，拖动查看细节，轻点画面就能找回工具栏。

<p align="center"><img src="assets/landscape.png" width="720" alt="横屏播放器，底部居中的常驻说话按钮"></p>

| 想做什么 | 怎么操作 |
| --- | --- |
| 看另一块显示器 | Mac 停止主机，在「共享屏幕」换屏后重新启动 |
| 点一下桌面 | Mac 允许桌面点击，手机点「操控」。完成后点「退出操控」 |
| 结束语音 | 松手停止送音，再点「Skydive → 结束监听」 |
| 在外面连接 | 用 [Tailscale 私网配对](GETTING_STARTED.md#在外面使用)，Mac 保持唤醒 |
| 观看时断线 | 画面会停在最后一帧。点「重新连接」继续看，或点「返回首页」退出 |
| Mac 已锁屏 | 提前开启[屏幕共享](mac/README.md#锁屏后远程登录)，从手机登录当前桌面 |

配对后，关闭主机窗口就可以离开。Mac 菜单栏的双箭头会显示连接状态，绿点表示正在共享画面，橙点表示正在接收手机语音。
