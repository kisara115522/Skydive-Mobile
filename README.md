# Skydive Mobile

Skydive Mobile is an independent Android companion for OpenAI’s [Skydive](https://learn.chatgpt.com/docs/features/skydive) that lets you view your Mac desktop, click on-screen controls and hold to talk.

**English** · [简体中文](README.zh-CN.md) · [v0.4.3](RELEASE_NOTES.en.md) · [MIT License](LICENSE)

## Get the apps

Install the Mac host and Android app from the same release, or build both from source.

| Platform | Build from source | Download |
| --- | --- | --- |
| Apple silicon Mac · macOS 14+ | [Build the Mac host](#build-from-source) | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) |
| Android 10+ | [Build the Android app](#build-from-source) | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) |
| iOS | — | **Coming soon** |

[Illustrated setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.md) · [Release notes and checksums](RELEASE_NOTES.en.md#verify-your-download)

## Let your agent install Skydive Mobile

Copy this prompt to an agent with access to your Mac. [Review the installation steps](install/en.md)

```text
Follow this guide to install and verify Skydive Mobile on my Mac and Android phone.
https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/install/en.md
```

## Product demo

<p align="center">
  <img src="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.gif" width="288" alt="A 24-second demo of pairing, desktop control, push to talk and reconnecting on Android">
  <br>
  <a href="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.mp4"><strong>Download with sound · 24 seconds · MP4</strong></a>
</p>

## Connect for the first time

1. **On your Mac**, open Skydive Mobile from Applications. Allow Screen Recording in the setup guide. If macOS prompts you, quit and reopen the app. The double chevron in the menu bar opens the host panel.
2. **On the same Wi-Fi**, select **Same Network** on the Mac, choose a display and set **Phone audio** to **Meter**. Select **Start Host → Add Phone**. For access over cellular, [set up Tailscale](GETTING_STARTED.en.md#away-from-home) before pairing.
3. **On Android**, tap **Scan QR Code**, scan the code on your Mac and confirm the address. Each code works once and expires after five minutes. Next time, tap **Connect Mac**.

<p align="center"><img src="assets/en/add.png" height="380" alt="Mac host showing Add Phone"> <img src="assets/en/android.png" height="380" alt="Android home screen showing Scan QR Code and Setup Guide"></p>

Both apps follow the system language by default. Select the globe on the Mac or **Language** at the bottom of the Android home screen to switch between English and Simplified Chinese.

## View and control your desktop

- **View details.** Rotate to landscape to hide the toolbars. Double-tap or pinch to zoom, drag to pan and select **Fit** to see the full display.
- **Send a click.** On the Mac, grant Accessibility access and enable **Settings → Allow clicks from paired phones**. On Android, select **Control** and tap a target. Select **Exit Control** to return to viewing.
- **Reconnect in place.** When the network drops, audio stops and the player keeps the last frame visible. Tap **Reconnect** to resume or **Return Home** to leave.

## Talk to Skydive

Keep **Skydive Mobile Mic** selected during installation. Hold **Test Mic** in portrait and check the level. Stop the host, choose **Phone Mic** and start it again. Select **Use Phone as Mac Input** and confirm that Skydive uses the same input. Keep your speakers or headphones as the output.

Grant Skydive Mobile Accessibility access and enable **Allow paired phones to send Skydive shortcuts** in the Mac host settings. Check your Mac’s shortcut assignments before using the phone controls.

| On Android | On the Mac |
| --- | --- |
| Skydive → Start Listening | Sends Option + Space once |
| Hold to Talk | Sends audio while held. Release to mute the phone. |
| Skydive → End Listening | Sends Shift + Command + Period once |

Check the Skydive panel to confirm that listening has ended before restoring the previous microphone. [Voice setup with screenshots](GETTING_STARTED.en.md#voice-setup)

## Remote access

For an end-to-end encrypted connection between your phone and Mac, sign in to [Tailscale](https://tailscale.com/download) on both devices with the same account. Enable MagicDNS and HTTPS, pair using **Tailscale**, and keep the Mac awake.

To [sign in to a locked Mac](mac/README.md#sign-in-to-a-locked-mac), enable Screen Sharing for your own account on a trusted network. HD playback resumes after unlock. Keep the session connected while viewing. Disconnecting or leaving the app may lock the Mac again.

## Build from source

Install [Xcode](https://developer.apple.com/xcode/) and [uv](https://docs.astral.sh/uv/getting-started/installation/) on an Apple silicon Mac. Android builds require JDK 21 and Android SDK 37.0.

```sh
git clone --branch v0.4.3 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
(cd android && ./gradlew :app:assembleDebug)
```

The Mac build prints the installer path on the final `Package` line. The debug APK is at `android/app/build/outputs/apk/debug/app-debug.apk`. Switching between the debug and release signing keys requires a fresh installation and pairing.

## License

Original project code is available under the [MIT License](LICENSE). Third-party components retain their respective licenses. See the [offline viewer notices](shared/login/README.md#third-party-software) and `ThirdPartyNotices.txt` in the Mac app.
