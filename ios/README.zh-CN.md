# iOS · Coming soon

[English](README.md) · **简体中文**

[v0.4.5](../RELEASE_NOTES.zh-CN.md) 提供 Mac 和 Android 安装包。以下内容面向 iPhone 源码开发与设备测试。

在运行 iOS 17 或更高版本的 iPhone 上看 Mac 桌面，按住说话，把声音送给 Mac 上的 Skydive。

[回到项目首页](../README.zh-CN.md) · [配对与语音图解](../GETTING_STARTED.md) · [设置 Mac 主机](../mac/README.zh-CN.md)

## 选择安装方式

### 用 Xcode 从源码运行

1. Mac 安装 [Xcode](https://developer.apple.com/xcode/)。在终端克隆应用源码分支，打开 iPhone 工程。

   ```sh
   git clone --branch v0.4.5 https://github.com/kisara115522/Skydive-Mobile.git
   cd Skydive-Mobile
   open ios/DiveRelay.xcodeproj
   ```

2. 在 Xcode 选择 **DiveRelay → TARGETS → DiveRelay → Signing & Capabilities**。保留自动签名，在 **Team** 选择自己的团队。如果 Xcode 提示标识符已被使用，把 **Bundle Identifier** 改成自己的唯一标识符。
3. 用数据线连接并解锁 iPhone，按提示信任这台 Mac。在 Xcode 顶部的运行目标里选择这台 iPhone，按 **⌘R**。
4. 如果系统提示开启[开发者模式](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)，在 iPhone 打开「设置 → 隐私与安全性 → 开发者模式」。按提示重启、解锁并确认开启，返回 Xcode 再按 **⌘R**。

### 安装 IPA

如果已有开发者为这台 iPhone 签名的 IPA，可以通过 Xcode 安装。

1. 将 iPhone 接到 Mac，解锁并信任这台电脑。首次使用时，按上面的步骤开启开发者模式。
2. 在 Xcode 打开 **Window → Devices and Simulators**，选中这台 iPhone。在 **Installed Apps** 下点 **＋**，选择 IPA。也可以用 [Apple Configurator](https://apps.apple.com/app/id1037126344) 安装。
3. 如果手头的 IPA 是为其他设备签名的，按上面的源码步骤改用自己的签名运行。[了解 Apple 开发设备安装方式](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices)

## 第一次配对

<p align="center">
  <img src="../shared/guide/add.png" height="360" alt="Mac 启动主机后点添加手机">
  <img src="../assets/iphone.png" height="360" alt="iPhone 首页扫码、相册和粘贴入口">
</p>

1. 打开 Mac 主机。两台设备在同一个 Wi-Fi 时选「同一网络」，出门前选「Tailscale」并在两端用同一账号连接。[配置网络和录屏](../GETTING_STARTED.md#在外面使用)
2. Mac 选「仅测音」，点「启动主机 → 添加手机」。iPhone 打开 Skydive Mobile，点「扫码配对」，扫自己 Mac 显示的二维码。
3. 核对 Mac 地址，点「连接」。等画面就绪，手机会从竖屏首页进入播放器。下次点「连接 Mac」即可。

也可以点「从相册识别」，用系统照片选择器选一张完整配对码截图，App 会在本机识别选中的照片。如果已有配对链接，复制完整链接再点「粘贴链接」。配对过的手机点右上角「…」，可以换机、重新扫码或忘记此 Mac。

### 权限怎么开

| 功能 | 首次使用时 | 需要重新开启时 |
| --- | --- | --- |
| 扫码 | 点「扫码配对」，允许使用相机 | 打开 iPhone「设置 → 隐私与安全性 → 相机」，开启 Skydive Mobile |
| 局域网连接 | 在本地网络提示中点「允许」 | 「设置 → 隐私与安全性 → 本地网络」 |
| 语音 | 点「启用麦克风」，允许访问 | 「设置 → 隐私与安全性 → 麦克风」 |
| 粘贴配对链接 | 点「粘贴链接」，按提示允许粘贴 | 也可改用扫码或相册 |

首页「图文教程」的配对和测音步骤可直接打开本机设置。回到 App 后，再点一次对应的功能。

## 看画面、说话和操控

- **看清细节** · 横过手机或点旋转按钮，工具栏会收起，半透明说话按钮留在底部中央。轻点画面唤回工具栏。双击或双指放大，拖动查看局部，点「全景」还原。
- **试麦克风** · 首次先点「启用麦克风」授权，竖屏按住「按住测音」，观察音量条。按[语音图解](../GETTING_STARTED.md#让-skydive-听见你)切换 Mac 输入后，再点「连接 Mac」。
- **开始对话** · 手机轻点画面，选「Skydive → 开始监听」。看见 Mac 开启监听后按住说话。松手停止送音，再点「Skydive → 结束监听」结束对话。
- **使用快捷键** · 开始监听发送 Option + 空格，结束监听发送 Shift + Command + 句号。先核对 Mac 上的快捷键绑定和监听状态。
- **虚拟鼠标。** 在 Mac 开启辅助功能和「允许已配对手机操控鼠标」。在手机上选择「操控」，单指滑动移动指针，轻触在指针处单击，长按并滑动即可拖拽。双指平移或缩放。选择「退出操控」返回观看模式。

- **语音模式。** 在 Mac 上选择「手机麦克风」，通过手机上的波形按钮切换语音模式。按键语音按住说话、松开静音。实时语音下，选择「开启麦克风」持续传输语音，轻触红色按钮即可静音。语音控件位于桌面画面下方。每次连接默认静音。

## 连接中断时

第一次连接时，画面就绪前会停在首页，可点「取消连接」。观看中断网，播放器会保留最后一帧，显示「连接已断开」。点「重新连接」继续观看，或点「返回首页」退出。

切到后台会停止串流。正常观看时回到前台，手机会尝试恢复连接。在断线页切到后台，再打开时会回到首页。Mac 锁屏或撤销设备授权后，手机会收起画面。重新连接从静音开始，准备好再按住说话。

## Mac 锁屏后登录

在 Mac 旁完成 [Tailscale 配对和屏幕共享设置](../mac/README.zh-CN.md#锁屏后远程登录)，保持 Mac 唤醒。

1. iPhone 点「连接 Mac」。看到锁屏提示后，点「远程登录」，核对主机名称，选择「在 App 内登录 Mac」。
2. 使用运行 Skydive 的 Mac 用户登录，选择原来的桌面。若仍显示锁屏窗口，在共享画面完成解锁。
3. 解锁后自动恢复高清，也可手动点「切回高清」。高清播放期间保留只读共享连接，断开或切到后台可能使 Mac 再次锁屏。

**使用 Screens 5** · 在「远程登录」点「复制已配对地址」，到 [Screens 5](https://help.edovia.com/en/screens-5/features/url-schemes) 用相同的主机名和「Mac 用户」认证保存连接。然后在「远程登录」点「使用已安装的 Screens 5」，用相同账户登录，再回来点「检查并重连」。

<details>
<summary>开发者参考 · 配对、媒体和本地验证</summary>

配对成功后，iPhone 将主机地址、局域网证书指纹和 P-256 签名私钥保存在本机钥匙串。每次重连都会签署新的挑战。同一网络与 IP 直连使用配对码中的证书指纹，Tailscale 域名模式使用系统证书校验。

AVSampleBufferDisplayLayer 显示 H.264 视频，AVAudioEngine 将手机音频转换为 48 kHz 单声道 PCM。内置登录通过非持久化 WKWebView 加载[离线组件](../shared/login/README.zh-CN.md)，仅连接已配对 Mac 的 Tailscale 私网地址和屏幕共享端口 5900。Mac 用户认证直接交给系统屏幕共享服务，登录资料只用于当前会话。

保留完整仓库目录，Xcode 会打包内置资源。选择 iPhone 模拟器，按 ⌘U 测试。需要运行合成画面和音频回环时，准备 iOS 17.4 或更新的模拟器、FFmpeg 和 uv，在仓库根目录启动测试服务，再运行测试。

```sh
uv run --frozen python ios/Tests/fixture.py
```

测试服务仅监听 `127.0.0.1:18861`，使用合成画面、模拟音频和预设的 Skydive 操作回执。测试结束按 Ctrl+C 关闭服务。

</details>
