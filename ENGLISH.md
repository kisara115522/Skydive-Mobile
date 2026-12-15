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

Use an agent with local access to your Mac. Expand the prompt, select the copy button in the code block and send the full text to your agent.

<details>
<summary><strong>Copy the installation prompt · Mac + Android</strong></summary>

```text
Install and verify Skydive Mobile on this Mac and my Android phone. Carry out the
   installation on both devices. When a step requires my input, identify the device and
   the exact control, then continue after I respond.

1. Check for an Apple silicon Mac running macOS 14 or later and an Android phone running
   Android 10 or later. Check available storage, existing installations and active
   sharing sessions. iOS is coming soon.
2. Download the Mac arm64 PKG and Android APK from the same stable release at
   https://github.com/kisara115522/Skydive-Mobile/releases/latest. Use only this
   project’s release assets. Verify both SHA-256 hashes against the published checksums,
   check the APK signature and review the installer source. Stop and report any
   mismatch.
3. Run the PKG with Skydive Mobile Mic selected by default. Ask me to complete any
   administrator prompt on the Mac. Reopen the app if macOS requests it. Open Skydive
   Mobile from Applications and verify its version, menu bar icon and microphone device.
   Upgrade in place and preserve settings and pairing. Ask before interrupting a
   session, uninstalling an app or clearing data.
4. Check ADB and the phone connection. Install Android SDK Platform-Tools if ADB is
   missing. If the phone is disconnected, offline or unauthorized, ask me to connect it
   with a USB data cable, unlock it, enable USB debugging if needed and approve this Mac
   after checking its identity. Wait for the phone and recheck. Exclude emulators and
   ask me to select the target if several phones are connected.
5. Run adb -s <confirmed-device> install -r <verified-apk-path>. Preserve the installed
   app if the signatures conflict and explain the options. Verify the package
   io.github.kisara115522.diverelay, version and launch state. If I choose manual
   installation, transfer the verified APK, guide me through installation and check the
   result.
6. Check Screen Recording, local network access, Android microphone access, Mac
   Accessibility, the virtual microphone and audio routing. For remote access, also
   check Tailscale on both devices, MagicDNS and HTTPS. Check macOS Screen Sharing only
   for locked Mac sign-in. Preserve existing audio and network settings. Distinguish
   granted, pending and unverified permissions. Leave all approvals and passwords to me
   and keep pairing codes private.
7. Report both installed versions, completed checks and outstanding permissions. Finish
   by asking me to follow the Mac Setup Guide and Android illustrated guide to grant the
   required permissions myself. Guide me through Start Host, Add Phone and Scan QR Code,
   then verify the live desktop and test the audio meter.
```

</details>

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
