# Skydive Mobile for iOS · Coming soon

**English** · [简体中文](README.zh-CN.md) · [Project home](../README.md) · [Mac host guide](../mac/README.md)

The [v0.4.4 release](../RELEASE_NOTES.en.md) includes the Mac host and Android app. This guide covers building and testing the iPhone client from source on iOS 17 or later.

## Run on your iPhone

1. Install [Xcode](https://developer.apple.com/xcode/) and open the project from a complete checkout.

   ```sh
   git clone --branch v0.4.4 https://github.com/kisara115522/Skydive-Mobile.git
   cd Skydive-Mobile
   open ios/DiveRelay.xcodeproj
   ```

2. In Xcode, select the **DiveRelay** app target, open **Signing & Capabilities**, leave automatic signing enabled and choose your team. If the bundle identifier is taken, choose a unique identifier.
3. Connect and unlock your iPhone. Trust the Mac if prompted, select your iPhone as the run destination and press **⌘R**.
4. If prompted, enable [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) in **Settings → Privacy & Security**, restart the phone, confirm your choice and run the app again.

If you already have a development IPA signed for your device, select the iPhone in **Xcode → Window → Devices and Simulators**. Under **Installed Apps**, select **+** and choose the IPA. [Apple’s device installation guide](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices)

## Pair with a Mac

1. [Set up the Mac host](../mac/README.md#install-and-pair). Choose **Same Network** for local Wi-Fi or [configure Tailscale](../GETTING_STARTED.en.md#away-from-home) before pairing for remote access.
2. On the Mac, select **Meter → Start Host → Add Phone**. Keep the code visible.
3. On the iPhone, tap **Scan QR Code**, allow camera access and verify the Mac address. Tap **Connect**. The player opens when the first frame is ready. Use **Connect Mac** next time.

Use **Choose Image** for a screenshot containing a single code, or **Paste Link** for a private pairing link. Open **More Options** on a paired iPhone to change or forget the Mac. The globe on the home screen selects English, Simplified Chinese or System Default.

## Permissions

| Feature | First use | To review access |
| --- | --- | --- |
| Scan a pairing code | Tap **Scan QR Code** and allow camera access. | Settings → Privacy & Security → Camera |
| Local streaming | Allow local network access when prompted. | Settings → Privacy & Security → Local Network |
| Phone audio | Tap **Enable Mic** and allow microphone access. | Settings → Privacy & Security → Microphone |
| Paste a pairing link | Approve the paste prompt after tapping **Paste Link**. | Use **Scan QR Code** or **Choose Image** as an alternative. |

The pairing and microphone steps in **Setup Guide** also open the app’s settings.

## View, talk and click

- Rotate to landscape to hide the toolbars. Tap the picture to bring them back. Pinch or double-tap to zoom, drag to pan and tap **Fit** to reset.
- Hold **Test Mic** in portrait and check the level. [Configure Phone Mic](../mac/README.md#check-the-microphone), select Skydive Mobile Mic as the Mac and Skydive input and reconnect.
- **Start Listening** sends Option + Space. **End Listening** sends Shift + Command + Period. Check your global shortcuts and confirm the listening state in Skydive. Hold the bottom button to transmit audio. Release to mute the phone.
- **Virtual mouse.** Grant Accessibility on the Mac and enable **Allow mouse control from paired phones**. Tap **Control** and slide one finger to move the pointer. Tap anywhere to click at the pointer, or hold and slide to drag. Lift to release. Use two fingers to pan or zoom. Tap **Exit Control** to return to viewing.

- **Voice modes.** With Phone Mic selected, use the waveform button to switch modes. Hold the bottom button to speak and release to mute, or choose live voice and tap the mic to start. Tap again to mute. Switching modes, losing the connection or leaving the app stops audio. Each connection starts muted.

**Direct IP** works with Tailscale or Headscale without MagicDNS or Serve. Use the same personal account on both devices. Leave the address blank for automatic detection or enter the Mac’s Tailscale IPv4 from its menu bar. Choose **Start Host → Add Phone** and scan the new code to pin the certificate. The phone must be able to reach the Mac on TCP 8443 within the private network. Unlock the Mac locally before connecting.

## Reconnect and sign in

If the stream drops, the last frame remains visible. Select **Reconnect** to resume playback or **Return Home** to leave. A new connection starts muted. Moving the app to the background stops the stream. Returning from a live session triggers a reconnect attempt.

For a locked Mac, [configure Screen Sharing](../mac/README.md#sign-in-to-a-locked-mac) for your account and pair over Tailscale. Tap **Remote Login**, verify the Mac name and select **Sign In to Mac**. Sign in to the current desktop. HD playback resumes on unlock. Use **Resume HD** for a manual check. Disconnecting or leaving the app closes the built-in session and may lock the Mac again.

If [Screens 5](https://help.edovia.com/en/screens-5/features/url-schemes) is installed, save the paired hostname there with Mac user authentication. Select **Open Screens 5** when offered. Close that session separately in Screens.

## Developer tests

The client stores the paired address, optional LAN certificate fingerprint and signing key in the device Keychain. Each reconnect signs a fresh challenge. The [offline sign-in component](../shared/login/README.md) runs in a nonpersistent web view. The native player uses AVSampleBufferDisplayLayer for H.264 video and AVAudioEngine for 48 kHz mono audio.

With FFmpeg and uv installed, start the test fixture from the repository root. Select an iOS 17.4 or later simulator in Xcode and press **⌘U**.

```sh
uv run --frozen python ios/Tests/fixture.py
```

The fixture listens on `127.0.0.1:18861` and uses synthetic video, audio and command responses. Press Ctrl+C to stop it.
