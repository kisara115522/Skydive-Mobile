# Skydive Mobile 0.4.5

**English** · [简体中文](RELEASE_NOTES.zh-CN.md) · [Home](README.md) · [Setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.md)

Control your Mac from Android, move the pointer with a virtual trackpad and talk to [Skydive](https://learn.chatgpt.com/docs/features/skydive) hands-free.

## Get the release

Install both packages to use English and Simplified Chinese across native controls, illustrated guides, permissions and in-app sign-in. Select the globe on the Mac or Language at the bottom of the Android home screen. Each device remembers its own preference.

| Platform | Download | Installation |
| --- | --- | --- |
| Apple silicon, macOS 14 or later | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Mac-arm64.pkg) | Open the package and keep Skydive Mobile Mic selected for voice. |
| Android 10 or later | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Android.apk) | Open the APK on your phone and tap **Install**. |
| iOS | **Coming soon** | |

[GitHub Release](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.5) · [Browse the v0.4.5 source](https://github.com/kisara115522/Skydive-Mobile/tree/v0.4.5) · [Build from source](README.md#build-from-source) · [MIT License](LICENSE)

The Mac app is ad hoc signed and has not been notarized by Apple. Check the package against the [published checksum](#verify-your-download). If macOS asks you to verify the developer, follow [Apple's instructions for opening a trusted app](https://support.apple.com/en-us/102445).

If you are switching from an Android debug build, keep your Mac nearby. The release uses a different signing key, so you will need to uninstall the debug build before installing the release and pairing again.

## In this release

The microphone now has its own space below the Mac desktop. The player preserves the display aspect ratio and keeps the mute button centered in portrait and landscape.

- **Voice controls.** The desktop stays in place when you switch between speaking and mute. Android shows the input level on the Test Mic button.
- **Guided troubleshooting.** Select **View setup guide** on an error to open the matching instructions and screenshot. Coverage includes pairing, network access, permissions, audio, virtual mouse control and remote sign-in.
- **Connection recovery.** Review the guide from a paused stream and return to the same screen to reconnect.
- **English and Simplified Chinese.** Both guides include a dedicated firewall illustration and revised permission instructions.

Install the Mac host and Android app from the same release. The Android APK uses the same signing certificate as v0.4.4. Existing release installations can upgrade in place.

## Verify your download

On a Mac, open Terminal in the folder containing the download. Run the command for your file, then compare all 64 characters with the matching SHA-256 value below.

**Mac installer**

```sh
shasum -a 256 Skydive-Mobile-0.4.5-Mac-arm64.pkg
```

```text
b6616ed58167b814d426bcb757d765bd0d7dbca646dcf0abba6d708d19de8b83
```

**Android app**

```sh
shasum -a 256 Skydive-Mobile-0.4.5-Android.apk
```

```text
4f9fcc7c658fa6cd88ceca4d4009a9f39ac59745476a9aff32ae478554296ea8
```

If the values differ, download a fresh copy from the links above and verify it before installing.
