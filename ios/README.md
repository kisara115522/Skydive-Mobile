# DiveRelay for iPhone

原生 iPhone 客户端，支持 iOS 17 及以上。它接收 Mac 端推送的 H.264 桌面画面，按住按钮时把麦克风音频送回 Mac。所有触摸手势只改变观看区域，不能点击 Mac 上的应用。

## 第一次连接

1. 在 Xcode 打开 [DiveRelay.xcodeproj](DiveRelay.xcodeproj)，选择 DiveRelay 目标，在 Signing & Capabilities 中选择自己的开发团队，按需修改 Bundle Identifier。连接 iPhone，选择设备后运行。工程没有第三方 iOS 依赖。只有重新生成工程时才需要 XcodeGen。
2. 在 Mac 和 iPhone 登录同一个 Tailscale 账号。按[主机说明](../README.md)启用可信 HTTPS，在仓库根目录运行 `./run.sh --tailnet --audio meter`。使用自备证书时，也可经配置了可信 HTTPS 的局域网连接。
3. 在手机上扫码或粘贴终端显示的一次性链接，核对主机名。只在自己信任的设备上操作。链接不写入偏好设置或历史记录。Mac 端的配对码在五分钟后失效，一次连接后需要新链接。
4. 手机显示画面后点「启用麦克风」，完成授权，再按住「按住测音」。测音模式只检查接收到的声音强度，不会把声音送入 Skydive。
5. 验证后再按主机说明设置 BlackHole 2ch 和 Mac 输入设备，使用 `./run.sh --tailnet --audio blackhole` 重新连接，手动开启 Mac 上的 Skydive 语音模式。

**松开只停止手机送音。** 断开后请在 Mac 单独确认 Skydive 已停止监听和执行。不要用敏感文档试运行。

## 观看与说话

- 竖屏默认保持完整桌面比例，黑色留边。横拿手机自动旋转，旋转按钮也可以手动切换。轻点画面隐藏或显示工具栏。
- 双击画面放大或还原。捏合放大后拖动调整区域，「全景」回到完整桌面。放大请求会发至 Mac 重新取景，最高 4 倍。
- 按住才采集并发送语音。松开、取消触摸、应用失焦或心跳过期均停止采集。切入后台会断开串流。手机不会把语音录成文件。
- 画面与音频通过同一条 WSS 连接传输。视频使用 AVSampleBufferDisplayLayer 解码显示，音频通过 AVAudioEngine 采集，转换为 48 kHz 单声道 PCM，每包 10 ms。服务端负责媒体路由。

## 本地验证

在 Xcode 选择 iPhone 模拟器，运行 Test。默认测试会检查配对链接、二进制字段、缩放和音频转换。可选的回环测试需要 iOS 17.4 或更新版本的 Debug 模拟器，以及安装了 FFmpeg 和 Mac 主机 Python 依赖的开发机。测试专用 HTTP 仅支持 Debug 模拟器的 127.0.0.1。

在仓库根目录先启动合成信号服务，保持该终端运行，再执行 Xcode Test。

```sh
uv run --frozen python ios/Tests/fixture.py
```

该服务只在 127.0.0.1 的 18861 端口提供生成的彩条信号。测试使用主机的 SocketSession 与音量计，验证视频回执、心跳、H.264 可显示状态和合成 PCM 上行，不访问桌面或麦克风。完成后按 Ctrl+C 停止服务。无服务时此项会跳过。

模拟器通过不代表真机时延、扫码、麦克风路由或 Skydive 控制都已验证。首次真机使用时，依次检查双屏切换、横竖屏、前后台切换、拔设备和网络中断。
