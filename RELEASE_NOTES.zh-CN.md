# Skydive Mobile 0.4.5

[English](RELEASE_NOTES.en.md) · **简体中文** · [项目首页](README.zh-CN.md) · [安装图解](GETTING_STARTED.md) · [Mac 主机指南](mac/README.zh-CN.md)

## 下载安装包

| 平台 | 下载 | 安装方式 |
| --- | --- | --- |
| macOS 14+ · Apple 芯片 | [Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Mac-arm64.pkg) | 双击安装包。使用语音功能时，保留勾选 Skydive Mobile Mic。 |
| Android 10+ | [Android APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Android.apk) | 在手机上打开 APK，点击「安装」。 |
| iOS | **Coming soon** | |

[GitHub Release](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.5) · [从源码构建](README.zh-CN.md#从源码构建) · [MIT 开源许可](LICENSE)

Mac 应用采用本地签名，安装包未经 Apple 公证。请先核对来源和[校验值](#验证下载文件)。如果系统提示无法验证开发者，请阅读 [Apple 的安装说明](https://support.apple.com/zh-cn/102445)。

Android v0.4.4 正式版可直接覆盖升级。调试版使用不同签名，切换到正式版前请确认可以在 Mac 上重新配对。

## 版本更新

语音控件移至 Mac 桌面画面下方。播放器按原始比例显示完整桌面，横竖屏均保留底部居中的静音按钮。

- **语音控制**　开启麦克风与静音时，桌面位置保持稳定。Android 在测音按钮上直接显示输入电平。
- **错误排查**　选择「查看图文教程」，可直接打开对应的解决方法和截图，覆盖配对、网络、系统权限、音频、虚拟鼠标和远程登录。
- **断线恢复**　可从暂停画面进入教程。关闭后返回原界面，选择「重新连接」即可恢复串流。
- **双语引导**　简体中文和英文教程均新增防火墙授权配图，并更新权限说明和操作指引。

请同时更新 Mac 主机与 Android 客户端。Android APK 沿用 v0.4.4 正式版签名，支持原位升级。

## 验证下载文件

在 Mac 终端进入下载目录，运行与文件对应的命令，将输出的 64 位摘要与下列值逐一比对。

**Mac 安装包**

```sh
shasum -a 256 Skydive-Mobile-0.4.5-Mac-arm64.pkg
```

```text
b6616ed58167b814d426bcb757d765bd0d7dbca646dcf0abba6d708d19de8b83
```

**Android 安装包**

```sh
shasum -a 256 Skydive-Mobile-0.4.5-Android.apk
```

```text
4f9fcc7c658fa6cd88ceca4d4009a9f39ac59745476a9aff32ae478554296ea8
```

如果摘要不匹配，请重新下载并在安装前再次核验。
