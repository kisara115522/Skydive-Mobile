# Skydive Mobile 0.4.3

[English](RELEASE_NOTES.en.md) · **简体中文** · [项目首页](README.zh-CN.md) · [安装图解](GETTING_STARTED.md) · [Mac 主机指南](mac/README.zh-CN.md)

## 下载安装包

| 平台 | 下载 | 安装方式 |
| --- | --- | --- |
| macOS 14+ · Apple 芯片 | [Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) | 双击安装包。使用语音功能时，保留勾选 Skydive Mobile Mic。 |
| Android 10+ | [Android APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) | 在手机上打开 APK，点击「安装」。 |
| iOS | **Coming soon** | |

[GitHub Release](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.3) · [从源码构建](README.zh-CN.md#从源码构建) · [MIT 开源许可](LICENSE)

Mac 应用采用本地签名，安装包未经 Apple 公证。请先核对来源和[校验值](#验证下载文件)。如果系统提示无法验证开发者，请阅读 [Apple 的安装说明](https://support.apple.com/zh-cn/102445)。

Android v0.4.1 正式版可覆盖升级。调试版使用不同签名，切换到正式版前请确认可以在 Mac 上重新配对。

## 版本更新

- **双语界面**　Mac 面板顶部的地球图标和 Android 首页底部的「语言」可分别设置简体中文、English 或跟随系统。切换语言后保留原有配对。
- **锁屏登录**　通过 Tailscale 配对并[配置系统屏幕共享](mac/README.zh-CN.md#锁屏后远程登录)后，可使用内置登录。Mac 解锁后自动恢复高清，识别到多块显示器时可切换视图。断开或切到后台可能使 Mac 重新锁屏。
- **麦克风恢复**　主机意外退出时保留虚拟输入。确认 Skydive 已结束监听后，可在主机「设置」中恢复原输入。

## 使用提示

安装麦克风后可直接打开主机。录屏授权若提示「退出并重新打开」，只需重开应用。

横屏时「按住说话」常驻底部。开始监听发送一次 Option + 空格，结束监听发送一次 Shift + Command + 句号。松手只停止手机送音，恢复原麦克风前请核对 Skydive 的监听状态。网络中断后可在播放器中点击「重新连接」。

## 验证下载文件

在 Mac 终端进入下载目录，运行与文件对应的命令，将输出的 64 位摘要与下列值逐一比对。

**Mac 安装包**

```sh
shasum -a 256 Skydive-Mobile-0.4.3-Mac-arm64.pkg
```

```text
123a2bd1cfb2c144f08ee5650f312e612e55adb50052807e32523abd699cf148
```

**Android 安装包**

```sh
shasum -a 256 Skydive-Mobile-0.4.3-Android.apk
```

```text
1466655ff195478e9de7e54cb28890d682cc376c835639836d8a89611fe65f7f
```

如果摘要不匹配，请重新下载并在安装前再次核验。
