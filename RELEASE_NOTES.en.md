# Skydive Mobile 0.4.4

**English** · [简体中文](RELEASE_NOTES.zh-CN.md) · [Home](README.md) · [Setup guide](GETTING_STARTED.en.md) · [Mac host guide](mac/README.md)

Control your Mac from Android, move the pointer with a virtual trackpad and talk to [Skydive](https://learn.chatgpt.com/docs/features/skydive) hands-free.

## Get the release

Install both packages to use English and Simplified Chinese across native controls, illustrated guides, permissions and in-app sign-in. Select the globe on the Mac or Language at the bottom of the Android home screen. Each device remembers its own preference.

| Platform | Download | Installation |
| --- | --- | --- |
| Apple silicon, macOS 14 or later | [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.4/Skydive-Mobile-0.4.4-Mac-arm64.pkg) | Open the package and keep Skydive Mobile Mic selected for voice. |
| Android 10 or later | [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.4/Skydive-Mobile-0.4.4-Android.apk) | Open the APK on your phone and tap **Install**. |
| iOS | **Coming soon** | |

[GitHub Release](https://github.com/kisara115522/Skydive-Mobile/releases/tag/v0.4.4) · [Browse the v0.4.4 source](https://github.com/kisara115522/Skydive-Mobile/tree/v0.4.4) · [Build from source](README.md#build-from-source) · [MIT License](LICENSE)

The Mac app is ad hoc signed and has not been notarized by Apple. Check the package against the [published checksum](#verify-your-download). If macOS asks you to verify the developer, follow [Apple's instructions for opening a trusted app](https://support.apple.com/en-us/102445).

If you are switching from an Android debug build, keep your Mac nearby. The release uses a different signing key, so you will need to uninstall the debug build before installing the release and pairing again.

## In this release

- **Direct IP** works on Tailscale and Headscale without MagicDNS or Serve. The Mac detects its address, with manual IPv4 entry available. Scan a new code to verify the host certificate.
- **Virtual mouse** turns the phone into a trackpad. Slide to move, tap to click at the pointer, hold and slide to drag. Use two fingers to pan or zoom.
- **Live voice** joins push-to-talk in the redesigned player. Choose a mode and use the bottom-center mic button to start or mute. Each connection starts muted.
- **3024-pixel video** is available in Mac Settings for fine text. The Android decoder uses the stream’s actual dimensions.
- **Remote sign-in** matches display layouts to the selected monitor, requests updates for that region and overlaps reading with rendering. Unrecognized layouts use the full desktop.
- **Android capture settings** let you choose which pages permit screenshots and recording. The bilingual guides include permission details, firewall instructions and connection troubleshooting.

Install both packages from this release. On the Mac, allow incoming connections for RelayHost.app if prompted. Use Tailscale hostname mode with HTTPS and Screen Sharing to sign in to a locked Mac. Direct IP and Same Network require local unlock.

**Compatibility** · Apple silicon with macOS 14+ · Android 10+ · iOS coming soon.

End listening in Skydive after muting your phone. Disconnecting or leaving the app can lock the Mac again.

## Verify your download

On a Mac, open Terminal in the folder containing the download. Run the command for your file, then compare all 64 characters with the matching SHA-256 value below.

**Mac installer**

```sh
shasum -a 256 Skydive-Mobile-0.4.4-Mac-arm64.pkg
```

```text
de03646bfd9850a9a41d29f2c117bfc78065145ef9bbfd6f46e5ac21cc5c4c60
```

**Android app**

```sh
shasum -a 256 Skydive-Mobile-0.4.4-Android.apk
```

```text
9f10e7fe28f46b18e1ee16e11d1b72cd1ee2f44c2068f40eb32c86db639c8f02
```

If the values differ, download a fresh copy from the links above and verify it before installing.
