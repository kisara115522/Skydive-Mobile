# Skydive Mobile 0.4.3

**English** · [简体中文](RELEASE_NOTES.zh-CN.md) · [Home](README.md) · [Setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.md)

Watch your Mac desktop on Android, tap to click, and hold a button to talk to [Skydive](https://learn.chatgpt.com/docs/features/skydive).

## Get the release

Install both packages to use English and Simplified Chinese across native controls, illustrated guides, permissions and in-app sign-in. Select the globe on the Mac or Language at the bottom of the Android home screen. Each device remembers its own preference.

| Platform | Download | Installation |
| --- | --- | --- |
| Apple silicon, macOS 14 or later | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) | Open the package and keep Skydive Mobile Mic selected for voice. |
| Android 10 or later | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) | Open the APK on your phone and tap **Install**. |
| iOS | **Coming soon** | |

[GitHub Release](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.3) · [Browse the v0.4.3 source](https://github.com/kisara115522/Skydive-Mobile/tree/v0.4.3) · [Build from source](README.md#build-from-source) · [MIT License](LICENSE)

The Mac app is ad hoc signed and has not been notarized by Apple. Check the package against the [published checksum](#verify-your-download). If macOS asks you to verify the developer, follow [Apple's instructions for opening a trusted app](https://support.apple.com/en-us/102445).

If you are switching from an Android debug build, keep your Mac nearby. The release uses a different signing key, so you will need to uninstall the debug build before installing the release and pairing again.

## In this release

- **Guided setup.** Open the Mac setup guide to grant screen recording access, choose a display and pair. Android offers a matching illustrated guide and shortcuts to app permissions.
- **Voice without a Mac restart.** The installer includes Skydive Mobile Mic. If the device is missing after installation, stop the host and choose **Refresh Audio Service** in the setup guide. If macOS asks you to quit and reopen Skydive Mobile after a permission change, relaunch the app.
- **A clear view in landscape.** The toolbars hide automatically. **Hold to Talk** stays at the bottom center. To send single clicks, enable the separate click permission on the Mac and tap **Control** on Android.
- **Manual reconnect.** If the network drops, the player pauses on the last frame and stops sending audio. Tap **Reconnect** to resume or **Return Home** to leave.
- **Away from home.** Pair over Tailscale for access over cellular or another Wi-Fi network. The host reads its HTTPS hostname from Tailscale at startup. [Set up Screen Sharing](mac/README.md#sign-in-to-a-locked-mac) in advance to sign in to a locked Mac.

## Before you disconnect

**Start Listening** sends Option + Space once. **End Listening** sends Shift + Command + Period once. Check your Mac shortcut assignments and watch the Skydive panel for the actual listening state.

Release the talk button to mute your phone. End listening in Skydive and confirm it has stopped before you stop the host or restore the previous microphone. Disconnecting or switching apps may lock the Mac again. Revocation ends the stream and in-app sign-in authorization. Close external viewer sessions separately.

## What changed in 0.4.3

- Switch languages on each device without reinstalling or pairing again.
- Resume HD after unlocking the Mac and select individual displays on supported layouts.
- Keep the virtual microphone selected on unexpected host exit. Restore the previous input only after confirming the end of listening.

## Verify your download

On a Mac, open Terminal in the folder containing the download. Run the command for your file, then compare all 64 characters with the matching SHA-256 value below.

**Mac installer**

```sh
shasum -a 256 Skydive-Mobile-0.4.3-Mac-arm64.pkg
```

```text
123a2bd1cfb2c144f08ee5650f312e612e55adb50052807e32523abd699cf148
```

**Android app**

```sh
shasum -a 256 Skydive-Mobile-0.4.3-Android.apk
```

```text
1466655ff195478e9de7e54cb28890d682cc376c835639836d8a89611fe65f7f
```

If the values differ, download a fresh copy from the links above and verify it before installing.
