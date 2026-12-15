# Skydive Mobile

**Skydive Mobile is an independent companion for OpenAI’s [Skydive](https://learn.chatgpt.com/docs/features/skydive), bringing live Mac desktop viewing, remote clicks and push-to-talk audio to Android.**

[English](ENGLISH.md) · [Chinese](README.md) · [v0.4.3](RELEASE_NOTES.en.md) · [MIT License](LICENSE)

## Get the apps

| Platform | Build from source | Download |
| --- | --- | --- |
| Apple silicon · macOS 14+ | [Build the Mac host](#build-from-source) | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) |
| Android 10+ | [Build the Android client](#build-from-source) | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) |
| iOS | — | **Coming soon** |

[Illustrated setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.en.md) · [Release notes and checksums](RELEASE_NOTES.en.md)

## Let your agent install Skydive Mobile

Copy this prompt to an agent with access to your Mac. [View the full installation guide](install/en.md)

```text
Follow this guide to install and verify Skydive Mobile on my Mac and Android phone.
https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/install/en.md
```

## Product demo

<p align="center">
  <img src="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.gif" width="288" alt="A 24-second guide to pairing, desktop control, voice and reconnecting on Android">
  <br>
  <a href="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.mp4"><strong>Download with sound · 24 seconds · MP4</strong></a>
</p>

The Mac host and Android client follow the system language. Use the globe at the top of the Mac panel or **Language** at the bottom of the Android home screen to switch between English and Simplified Chinese.

## A mobile workspace for Mac

**Live desktop** Select a display and streaming resolution on the Mac. Rotate the phone for an unobstructed landscape view, double-tap or pinch to zoom, and drag to inspect details.

**Voice and touch** Hold the bottom button to transmit audio. Release to mute the phone. For remote clicks, grant Accessibility access on the Mac, enable **Allow clicks from paired phones** and select **Control** on Android.

**Private connectivity** Pair on the same Wi-Fi network or use Tailscale for an end-to-end encrypted connection between Android and Mac. If the stream drops, the last frame stays visible. Select **Reconnect** to reconnect or **Return Home** to leave.

## First connection

1. Install the Mac PKG. For voice, include **Skydive Mobile Mic**. Launch Skydive Mobile from Applications and select **Allow Screen Recording**. Grant Screen Recording in System Settings. If macOS requests it, quit and reopen the app. The double chevron in the menu bar opens the host panel.
2. Install the APK on Android. Connect both devices to the same Wi-Fi network. On the Mac, select **Same Network**, **Meter**, **Start Host** and **Add Phone**.
3. Select **Scan QR Code** on Android and confirm the Mac address. Each code is valid once for five minutes. Select **Connect Mac** for subsequent sessions.

<p align="center"><img src="assets/en/add.png" height="380" alt="Add Phone on the Mac"> <img src="assets/en/android.png" height="380" alt="Android home and scan controls"></p>

## Skydive voice controls

Tap **Test Mic** on Android, grant microphone access, then hold the button and check the input level. Stop the host, select **Phone Mic** and start the host again. Select Skydive Mobile Mic as the input on both the Mac and Skydive. Keep your usual speakers or headphones for output.

Grant Skydive Mobile access in Privacy & Security → Accessibility. Under **Settings**, enable **Allow paired phones to send Skydive shortcuts**.

| Android command | Mac action |
| --- | --- |
| Start Listening | Sends Option + Space once |
| Hold to Talk | Transmits audio while held |
| End Listening | Sends Shift + Command + Period once |

Check the global shortcut assignments on the Mac. Confirm the listening state in Skydive before speaking or restoring the previous microphone.

## Remote access

Install [Tailscale](https://tailscale.com/download) on both devices and sign in with the same account. Enable MagicDNS and HTTPS, then pair using **Tailscale**. Keep the Mac awake. To sign in to a locked Mac, enable Screen Sharing for your account on a trusted network, then select **Sign In to Mac** on Android. After signing in, select **Resume HD** to resume HD playback. Close the separate Screen Sharing session when finished. Revoking a phone ends its stream and in-app sign-in authorization. End external viewer sessions separately.

## Build from source

Install [Xcode](https://developer.apple.com/xcode/) and [uv](https://docs.astral.sh/uv/getting-started/installation/) on an Apple silicon Mac. Android builds require JDK 21 and Android SDK 37.0.

```sh
git clone --branch v0.4.3 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
(cd android && ./gradlew :app:assembleDebug)
```

The Mac build prints the installer path on the final `Package` line. The debug APK is located at `android/app/build/outputs/apk/debug/app-debug.apk`. Switching from a debug build to the signed Android release requires a fresh installation and pairing.

## License

Original project code is available under the [MIT License](LICENSE). Third-party components retain their respective licenses, including the [offline viewer](shared/login/README.md) and the dependencies listed in the Mac app’s ThirdPartyNotices.txt.
