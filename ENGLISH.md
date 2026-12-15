# Skydive Mobile

**Skydive Mobile is an independent companion for OpenAI’s [Skydive](https://learn.chatgpt.com/docs/features/skydive), bringing live Mac desktop viewing, remote clicks and push-to-talk audio to Android.**

[English](ENGLISH.md)　·　[简体中文](README.md)　·　[v0.4.1](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.1)　·　[MIT License](LICENSE)

## Get the apps

| Platform | Build from source | Download |
| --- | --- | --- |
| Apple silicon · macOS 14+ | [Build the Mac host](#build-from-source) | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.1/Skydive-Mobile-0.4.1-Mac-arm64.pkg) |
| Android 10+ | [Build the Android client](#build-from-source) | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.1/Skydive-Mobile-0.4.1-Android.apk) |
| iOS | — | **Coming soon** |

[Illustrated setup guide](GETTING_STARTED.md)　·　[Mac settings](mac/README.md)　·　[Release notes and checksums](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.1)

<p align="center"><img src="assets/landscape.png" width="820" alt="Landscape view with push-to-talk at the bottom center"></p>

## A mobile workspace for Mac

**Live desktop**　Select a display and streaming resolution on the Mac. Rotate the phone for an unobstructed landscape view, double-tap or pinch to zoom, and drag to inspect details.

**Voice and touch**　Hold the bottom button to transmit audio. Release to mute the phone. For remote clicks, grant Accessibility access on the Mac, enable **允许已配对手机点击共享屏幕** and select **操控** on Android.

**Private connectivity**　Pair on the same Wi-Fi network or use Tailscale for an end-to-end encrypted connection between Android and Mac. If the stream drops, the last frame stays visible. Select **重新连接** to reconnect or **返回首页** to leave.

## First connection

The app uses Chinese controls. The corresponding labels appear below.

1. Install the Mac PKG. For voice, include **Skydive Mobile Mic**. Launch Skydive Mobile from Applications and select **允许屏幕录制**. Grant Screen Recording in System Settings. If macOS requests it, quit and reopen the app. The double chevron in the menu bar opens the host panel.
2. Install the APK on Android. Connect both devices to the same Wi-Fi network. On the Mac, select **同一网络** (Same network), **仅测音** (Audio meter), **启动主机** (Start Host) and **添加手机** (Add Phone).
3. Select **扫描配对码** (Scan QR Code) on Android and confirm the Mac address. Each code is valid once for five minutes. Select **连接 Mac** for subsequent sessions.

<p align="center"><img src="shared/guide/add.png" height="380" alt="Add Phone on the Mac">　<img src="assets/android.png" height="380" alt="Android home and scan controls"></p>

## Skydive voice controls

Tap **按住测音** on Android, grant microphone access, then hold the button and check the input level. Stop the host, select **手机麦克风** (Phone microphone) and start the host again. Select Skydive Mobile Mic as the input on both the Mac and Skydive. Keep your usual speakers or headphones for output.

Grant Skydive Mobile access in Privacy & Security → Accessibility. Under **设置** (Settings), enable **允许已配对手机打开 Skydive 和发送语音快捷键**.

| Android command | Mac action |
| --- | --- |
| 开始监听 · Start Listening | Sends Option + Space once |
| 按住说话 · Push to Talk | Transmits audio while held |
| 结束监听 · End Listening | Sends Shift + Command + Period once |

Check the global shortcut assignments on the Mac. Confirm the listening state in Skydive before speaking or restoring the previous microphone.

## Remote access

Install [Tailscale](https://tailscale.com/download) on both devices and sign in with the same account. Enable MagicDNS and HTTPS, then pair using **外出 · Tailscale**. Keep the Mac awake. To sign in to a locked Mac, enable Screen Sharing for your account on a trusted network, then select **在 App 内登录 Mac** on Android. After signing in, select **检查并切回高清** to resume HD playback. Close the separate Screen Sharing session when finished. Revoking a phone in Skydive Mobile controls the streaming session only.

## Build from source

Install [Xcode](https://developer.apple.com/xcode/) and [uv](https://docs.astral.sh/uv/getting-started/installation/) on an Apple silicon Mac. Android builds require JDK 21 and Android SDK 37.0.

```sh
git clone --branch v0.4.1 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
(cd android && ./gradlew :app:assembleDebug)
```

The Mac build prints the installer path on the final `Package` line. The debug APK is located at `android/app/build/outputs/apk/debug/app-debug.apk`. Switching from a debug build to the signed Android release requires a fresh installation and pairing.

## License

Original project code is available under the [MIT License](LICENSE). Third-party components retain their respective licenses, including the [offline viewer](shared/login/README.md) and the dependencies listed in the Mac app’s ThirdPartyNotices.txt.
