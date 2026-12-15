# Skydive Mobile 0.4.4

[English](RELEASE_NOTES.en.md) · **简体中文** · [项目首页](README.zh-CN.md) · [安装图解](GETTING_STARTED.md) · [Mac 主机指南](mac/README.zh-CN.md)

## 下载安装包

| 平台 | 下载 | 安装方式 |
| --- | --- | --- |
| macOS 14+ · Apple 芯片 | [Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.4/Skydive-Mobile-0.4.4-Mac-arm64.pkg) | 双击安装包。使用语音功能时，保留勾选 Skydive Mobile Mic。 |
| Android 10+ | [Android APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.4/Skydive-Mobile-0.4.4-Android.apk) | 在手机上打开 APK，点击「安装」。 |
| iOS | **Coming soon** | |

[GitHub Release](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.4) · [从源码构建](README.zh-CN.md#从源码构建) · [MIT 开源许可](LICENSE)

Mac 应用采用本地签名，安装包未经 Apple 公证。请先核对来源和[校验值](#验证下载文件)。如果系统提示无法验证开发者，请阅读 [Apple 的安装说明](https://support.apple.com/zh-cn/102445)。

Android v0.4.3 正式版可直接覆盖升级。调试版使用不同签名，切换到正式版前请确认可以在 Mac 上重新配对。

## 版本更新

在 Android 上使用虚拟触控板操控 Mac，切换按键语音与实时语音，通过私网 IP 配对。

- **IP 直连**支持官方 Tailscale 与自建 Headscale，无需 MagicDNS 或 Serve。Mac 自动识别本机私网地址，也可手动填写 IPv4。切换连接方式后请重新扫码验证证书。
- **虚拟鼠标**支持单指滑动移动指针，轻点单击，长按拖拽。双指可平移或缩放画面。
- **实时语音**与按键语音可在新版播放器中切换。选择模式后，通过底部居中的麦克风按钮开麦或静音。每次连接默认静音。
- **3024 超清画质**可在 Mac 设置中开启。Android 按实际串流尺寸初始化解码器。
- **远程登录**根据显示器布局匹配选中的屏幕，按区域请求刷新，并行读取与渲染。无法匹配时显示完整桌面。
- **Android 截屏与录屏**可按页面分别设置。双语教程新增权限用途、防火墙弹窗和连接排查说明。

请同时更新 Mac 和 Android。若 macOS 询问是否允许 RelayHost.app 接收传入连接，请点「允许」。锁屏登录使用 Tailscale 域名模式并开启 HTTPS 和屏幕共享。IP 直连和同一网络模式请先在 Mac 本机解锁。

**系统要求** · Apple 芯片 Mac，macOS 14 及以上 · Android 10 及以上 · iOS 即将推出。

关闭手机麦克风后，仍需在 Skydive 结束监听。切到后台或断开连接可能使 Mac 重新锁屏。

## 验证下载文件

在 Mac 终端进入下载目录，运行与文件对应的命令，将输出的 64 位摘要与下列值逐一比对。

**Mac 安装包**

```sh
shasum -a 256 Skydive-Mobile-0.4.4-Mac-arm64.pkg
```

```text
de03646bfd9850a9a41d29f2c117bfc78065145ef9bbfd6f46e5ac21cc5c4c60
```

**Android 安装包**

```sh
shasum -a 256 Skydive-Mobile-0.4.4-Android.apk
```

```text
9f10e7fe28f46b18e1ee16e11d1b72cd1ee2f44c2068f40eb32c86db639c8f02
```

如果摘要不匹配，请重新下载并在安装前再次核验。
