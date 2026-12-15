# Skydive Mobile

Skydive Mobile is an independent companion for OpenAI’s [Skydive](https://learn.chatgpt.com/docs/features/skydive) that lets you see your Mac desktop, click a target and hold to talk from an iPhone or Android phone.

## Choose your install

| Device | [Build from source](https://github.com/kisara115522/Skydive-Mobile/tree/feature/in-app-mac-login) | [Install from Releases](https://github.com/kisara115522/Skydive-Mobile/releases) |
| --- | --- | --- |
| Apple silicon Mac, macOS 14+ | Run `./mac/build.sh` with Xcode and [uv](https://docs.astral.sh/uv/getting-started/installation/) installed. Open the PKG printed at the end. | Open the DMG and run the PKG inside. |
| Android 10+ | With JDK 21 and Android SDK 37.0, run `./gradlew :app:assembleDebug` in `android`. | Open the APK on your phone. |
| iPhone, iOS 17+ | Open `ios/DiveRelay.xcodeproj` in Xcode. Choose your team and iPhone, then run. | Use Xcode’s Devices and Simulators window to install an IPA signed for your device. |

Install the Mac host and one phone app. While we prepare the first packaged builds, use the source branch for the illustrated guide and in-place reconnect.

```sh
git clone --branch feature/in-app-mac-login https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
```

## Pair over Wi-Fi

The app uses Chinese controls. Here are the labels to look for.

1. Install **Skydive Mobile Mic** with the Mac host if you want voice. Save your work and restart after installing the driver. Open Skydive Mobile from Applications. The double chevron in the menu bar brings it back.
2. Select **允许屏幕录制** (Allow Screen Recording). Turn on Skydive Mobile in System Settings → Privacy & Security → Screen & System Audio Recording. Reopen the app when prompted.
3. Join the same Wi-Fi network. Select **同一网络** (Same network), pick a display under **共享屏幕** and choose **仅测音** (Audio meter). Allow local network access when prompted.
4. Click **启动主机** (Start Host), then **添加手机** (Add Phone). Scan your own Mac’s QR code using **扫码配对** on iPhone or **扫描配对码** on Android. You can also use **从相册识别** (Choose a screenshot). Check the Mac address and tap **连接** (Connect). Each code works once for five minutes.
5. Next time, tap **连接 Mac**. One phone can watch at a time.

<p align="center"><img src="shared/guide/host.png" width="358" alt="Select your display and start the Mac host"> <img src="shared/guide/add.png" width="358" alt="Add a phone from the Mac panel"></p>

## Use voice

First try the meter. On iPhone tap **启用麦克风** (Enable microphone). On Android, tap **按住测音**. Allow mic access, then hold **按住测音** and check the level. Back on the Mac, choose **停止主机** (Stop Host), switch to **手机麦克风** (Phone microphone) and start again. Set both the Mac input and Skydive’s input to **Skydive Mobile Mic**. Keep your usual speakers or headphones for output.

Open Skydive on your Mac and complete its setup. Under Privacy & Security → Accessibility, allow Skydive Mobile. In the host’s **设置** (Settings), turn on **允许已配对手机唤起 Skydive 和操作监听按钮**. Reconnect on your phone.

- Tap **Skydive → 开始监听** (Start Listening) and check the Mac panel.
- Hold **按住说话** to send your voice. Release to mute the phone.
- Tap **结束监听** (End Listening) and check Skydive before switching back to your usual mic.

## Navigate the desktop

<p align="center"><img src="assets/landscape.png" width="720" alt="Push-to-talk stays at the bottom in landscape"></p>

Tap the picture for the toolbars. Double tap to zoom, drag to pan and use **全景** to reset. For left clicks, grant Accessibility to Skydive Mobile and enable **允许已配对手机点击共享屏幕** on the Mac, then tap **操控** on the phone. **退出操控** returns to viewing.

If the stream drops, the last frame stays visible and audio stops. Tap **重新连接** to reconnect or **返回首页** to leave. Locking the Mac ends screen sharing in the player.

## Connect away from home

Before leaving, install [Tailscale](https://tailscale.com/download) on both devices. Sign in with the same account, turn on MagicDNS and [HTTPS](https://tailscale.com/docs/how-to/set-up-https-certificates), then pair using **外出 · Tailscale**. Keep your Mac awake. For a locked Mac, enable [Screen Sharing](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac) for your own account on trusted networks. On Android tap **在 App 内登录 Mac**. On iPhone tap **远程登录 → 在 App 内登录**. Sign in to the same Mac desktop and tap **检查并切回高清** (Resume HD).

[Illustrated steps in Chinese](GETTING_STARTED.md) · [Mac settings](mac/README.md) · [iPhone setup](ios/README.md)
