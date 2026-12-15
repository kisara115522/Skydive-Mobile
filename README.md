<p align="center">
  <a href="#product-demo"><picture><source media="(max-width: 700px)" srcset="assets/readme/hero-en-mobile.webp"><img src="assets/readme/hero-en.webp" width="100%" alt="Skydive Mobile · Your Mac desktop on Android. Move the pointer. Talk hands-free."></picture></a>
</p>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a> &nbsp; <a href="RELEASE_NOTES.en.md"><img src="assets/readme/release.svg" height="22" alt="Release v0.4.5"></a> <a href="LICENSE"><img src="assets/readme/license.svg" height="22" alt="MIT License"></a><br>
  <a href="#product-demo">Demo</a> &nbsp;·&nbsp; <a href="GETTING_STARTED.en.md">Setup</a> &nbsp;·&nbsp; <a href="#let-your-agent-install-skydive-mobile">Agent&nbsp;install</a> &nbsp;·&nbsp; <a href="#build-from-source">Source</a>
</p>

<p align="center">
  <strong>Skydive Mobile</strong> is an independent, open-source Android companion for OpenAI’s <a href="https://learn.chatgpt.com/docs/features/skydive">Skydive</a> on Mac.
</p>

## Get the apps

Download the Mac host for Apple silicon and the Android app, or [build from source](#build-from-source).

<p align="center">
  <a href="https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Mac-arm64.pkg"><picture><source media="(max-width: 700px)" srcset="assets/readme/mac-en-mobile.webp"><img src="assets/readme/mac-en.webp" width="48%" alt="Download the Mac host · Apple silicon · macOS 14+ · PKG"></picture></a>&nbsp;&nbsp;<a href="https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Android.apk"><picture><source media="(max-width: 700px)" srcset="assets/readme/android-en-mobile.webp"><img src="assets/readme/android-en.webp" width="48%" alt="Download the Android app · Android 10+ · APK"></picture></a>
</p>

<p align="center">
  <a href="RELEASE_NOTES.en.md#verify-your-download">Verify downloads</a> &nbsp;·&nbsp; iOS&nbsp;<strong>Coming soon</strong>
</p>

## Product demo

<p align="center">
  <a href="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.mp4"><picture><source media="(max-width: 700px)" srcset="assets/readme/tour-en-mobile.webp"><img src="assets/readme/tour-en.webp" width="100%" alt="Product tour · Pair your phone, control the pointer, talk to Skydive and reconnect in place. Open the video with sound."></picture></a>
</p>

<p align="center">
  <a href="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.mp4"><strong>Download the original v0.4.1 video with sound</strong></a> &nbsp;·&nbsp; 24 seconds &nbsp;·&nbsp; MP4
</p>

<details>
<summary>Play the original v0.4.1 video here without sound</summary>

<p align="center">
  <img src="https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/assets/demo/skydive-en.gif" width="288" alt="Skydive Mobile pairing, landscape mode, remote clicks, voice and reconnection">
</p>

</details>

## Let your agent install Skydive Mobile

Give this prompt to an agent that can run commands on your Mac. [See what it will do](install/en.md).

```text
Follow this guide to install and verify Skydive Mobile on my Mac and Android phone.
https://raw.githubusercontent.com/kisara115522/Skydive-Mobile/main/install/en.md
```

## Connect for the first time

1. **Open the Mac host.** Launch Skydive Mobile from Applications. Allow Screen Recording and reopen the app if macOS prompts you. The double chevron in the menu bar opens the host panel.
2. **Choose a display.** On the same Wi-Fi, select **Same Network** on the Mac. Pick the display running Skydive and set **Phone audio** to **Meter**. Select **Start Host → Add Phone**. For cellular access, [set up Tailscale](GETTING_STARTED.en.md#away-from-home) before pairing.
3. **Scan the code on your Mac.** On Android, tap **Scan QR Code**, check the Mac address and tap **Connect**. Each code works once and expires after five minutes. Next time, just tap **Connect Mac**.

<p align="center">
  <img src="assets/en/add.png" width="37%" alt="Mac host with Add Phone highlighted">
  <img src="assets/en/pair.png" width="37%" alt="Sample pairing code on the Mac">
  <img src="assets/en/android.png" width="20%" alt="Android home screen with Scan QR Code">
</p>

Both apps follow the system language. Use the globe on your Mac or **Language** on Android to switch between English and Simplified Chinese.

[Illustrated setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.md) · [Troubleshooting](GETTING_STARTED.en.md#troubleshooting)

## View and control your desktop

- **See the whole display.** Turn your phone sideways to hide the toolbars. Double-tap or pinch to zoom, drag to pan and tap **Fit** to reset the view.
- **Virtual mouse.** Grant Accessibility on the Mac and enable **Allow mouse control from paired phones**. Tap **Control** and slide one finger to move the pointer. Tap anywhere to click at the pointer, or hold and slide to drag. Lift to release. Use two fingers to pan or zoom. Tap **Exit Control** to return to viewing.
- **Resume after a drop.** Audio stops and the last frame stays visible. Tap **Reconnect** to resume in place or **Return Home** to leave.

## Talk to Skydive

**Voice modes.** Choose **Phone Mic** on your Mac. On Android, tap the waveform to switch between Push to Talk and Live Mic. Hold to speak and release to mute, or tap **Start mic** for continuous audio. Tap the red button to mute. The microphone stays below the desktop. Each connection starts muted.

<p align="center">
  <img src="assets/en/active.png" width="100%" alt="The entire desktop remains visible above the active microphone">
</p>

Keep **Skydive Mobile Mic** selected in the Mac installer. With your phone upright, hold **Test Mic** and check the level. On the Mac, stop the host, select **Phone Mic** and start the host again. Select **Use Phone as Mac Input**. Choose **Skydive Mobile Mic** in Skydive and keep your usual speakers or headphones for output.

Grant Skydive Mobile Accessibility access and enable **Allow paired phones to send Skydive shortcuts** in the host settings. Check the shortcuts on your Mac before you start.

| On Android | On your Mac |
| --- | --- |
| Skydive → Start Listening | Sends <kbd>Option</kbd> + <kbd>Space</kbd> once |
| Hold to Talk | Streams your voice while you hold the button. Release to mute. |
| Skydive → End Listening | Sends <kbd>Shift</kbd> + <kbd>Command</kbd> + <kbd>.</kbd> once |

Confirm that listening has ended in Skydive before restoring your previous microphone. [Voice setup with screenshots](GETTING_STARTED.en.md#voice-setup)

**Screenshots and recording.** At the bottom of Android Home, select **Screen capture**. Enable the paired home screen, desktop or Mac sign-in window separately. Select **Save**. Enabled pages can also appear during screen sharing.

**Help at the point of failure.** Select **View setup guide** on an error to open the matching instructions and screenshot. Close the guide to return to the app. After a network interruption, **Reconnect** remains available on the paused desktop.

## Remote access

**Away from home.** Choose [Direct IP](GETTING_STARTED.en.md#away-from-home) for Tailscale or Headscale without MagicDNS. For sign-in to a locked Mac, choose Tailscale hostname mode and enable HTTPS.

**When your Mac locks.** [Set up Screen Sharing](mac/README.md#sign-in-to-a-locked-mac) for your own account on a trusted network. On Android, tap **Sign In to Mac**. HD playback resumes after you unlock the desktop. Stay connected while viewing, as leaving the app or disconnecting may lock the Mac again. Revoking a phone ends its stream and built-in sign-in session. Close external viewers separately.

## Build from source

Install [Xcode](https://developer.apple.com/xcode/) and [uv](https://docs.astral.sh/uv/getting-started/installation/) on an Apple silicon Mac. Android builds require JDK 21 and Android SDK 37.0.

```sh
git clone --branch v0.4.5 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
(cd android && ./gradlew :app:assembleDebug)
```

The Mac build prints the installer path on the final `Package` line. The debug APK is at `android/app/build/outputs/apk/debug/app-debug.apk`. Switching between the debug and release signing keys requires a fresh installation and pairing.

## License

Original project code is available under the [MIT License](LICENSE). Third-party components retain their respective licenses. See the [offline viewer notices](shared/login/README.md#third-party-software) and `ThirdPartyNotices.txt` in the Mac app.
