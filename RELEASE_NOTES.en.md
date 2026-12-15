# Skydive Mobile 0.4.1

[English](RELEASE_NOTES.en.md) · [Chinese](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.1) · [Home](ENGLISH.md) · [Setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.en.md)

Watch your Mac desktop on Android, tap to click, and hold a button to talk to [Skydive](https://learn.chatgpt.com/docs/features/skydive).

## Get the release

Install the Mac host and Android app together. Both apps in v0.4.1 use Chinese controls. The [English reference views](GETTING_STARTED.en.md) show where to find each button.

| Platform | Download | Installation |
| --- | --- | --- |
| Apple silicon, macOS 14 or later | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.1/Skydive-Mobile-0.4.1-Mac-arm64.pkg) | Open the package and keep Skydive Mobile Mic selected for voice. |
| Android 10 or later | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.1/Skydive-Mobile-0.4.1-Android.apk) | Open the APK on your phone and tap **Install**. |
| iOS | **Coming soon** | |

[Browse the v0.4.1 source](https://github.com/kisara115522/Skydive-Mobile/tree/v0.4.1) · [Build from source](ENGLISH.md#build-from-source) · [MIT License](LICENSE)

The Mac app is ad hoc signed and has not been notarized by Apple. Check the package against the [published checksum](#verify-your-download). If macOS asks you to verify the developer, follow [Apple's instructions for opening a trusted app](https://support.apple.com/en-us/102445).

If you are switching from an Android debug build, keep your Mac nearby. The release uses a different signing key, so you will need to install it separately from the debug build and pair again.

## In this release

- **Guided setup.** Open the Mac setup guide to grant screen recording access, choose a display and pair. Android offers a matching illustrated guide and shortcuts to app permissions.
- **Voice without a Mac restart.** The installer loads Skydive Mobile Mic during setup. If macOS asks you to quit and reopen Skydive Mobile after a permission change, relaunch the app.
- **A clear view in landscape.** The toolbars hide automatically. **Hold to Talk** stays at the bottom center. To send single clicks, enable the separate click permission on the Mac and tap **Control** on Android.
- **Manual reconnect.** If the network drops, the player pauses on the last frame and stops sending audio. Tap **Reconnect** to resume or **Return Home** to leave.
- **Away from home.** Pair over Tailscale for access over cellular or another Wi-Fi network. The host reads its HTTPS hostname from Tailscale at startup. [Set up Screen Sharing](mac/README.en.md#sign-in-to-a-locked-mac) in advance to sign in to a locked Mac.

## Before you disconnect

**Start Listening** sends Option + Space once. **End Listening** sends Shift + Command + Period once. Check your Mac shortcut assignments and watch the Skydive panel for the actual listening state.

Release the talk button to mute your phone. End listening in Skydive and confirm it has stopped before you stop the host or restore the previous microphone. If you opened a separate Screen Sharing session, close it in the viewer as well. Revoking a phone ends its Skydive Mobile stream only.

## Verify your download

On a Mac, open Terminal in the folder containing the download. Run the command for your file, then compare all 64 characters with the matching SHA-256 value below.

**Mac installer**

```sh
shasum -a 256 Skydive-Mobile-0.4.1-Mac-arm64.pkg
```

```text
6ffb4faddc8381e88debc18fcad055abfa5434f33d756a8dca5d44dcda24b100
```

**Android app**

```sh
shasum -a 256 Skydive-Mobile-0.4.1-Android.apk
```

```text
0930da680353f9a4180dc44e9965616d5c4b66ad5ffb19cc98b4d048d7a811f5
```

If the values differ, download a fresh copy from the links above and verify it before installing.
