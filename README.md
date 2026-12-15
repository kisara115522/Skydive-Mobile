# Skydive Mobile

**Watch your Mac and talk to ChatGPT Skydive from Android or iPhone.** Skydive Mobile is an independent prototype, unaffiliated with OpenAI. It streams the Mac desktop to a native phone app. Hold to send your voice to a virtual microphone on the Mac, where you start [Skydive](https://learn.chatgpt.com/docs/features/skydive) yourself.

出门前扫码配对一次，之后用蜂窝网络或外面的 Wi-Fi 打开 App，点「连接 Mac」。两端保持同一个 Tailscale 账号在线，Mac 保持唤醒、解锁并运行主机。手机看实时桌面，按住说话。竖屏完整显示，横屏自动适配，也可以手动切换。双击或双指放大，让 Mac 重新采集局部区域。触摸只改变观看范围，不会点击 Mac 上的内容。

> **Early testing.** Android 15 emulator displayed a live Mac desktop. The iOS simulator passed a synthetic video and audio loopback. Physical phone latency, real microphone input, and Skydive acting on the forwarded voice still need validation. No App Store or Play Store release.

<p align="center">
  <img src="assets/android.png" height="422" alt="Android pairing screen">
  &nbsp;&nbsp;
  <img src="assets/iphone.png" height="422" alt="iPhone pairing screen">
</p>

## Quick start

1. On the Mac, install Xcode command line tools and [uv](https://docs.astral.sh/uv/). Grant Screen Recording to the launching terminal. The Mac must be awake and unlocked. Use non-sensitive content while testing.
2. Sign in to [Tailscale](https://tailscale.com/docs/features/tailscale-serve) on both devices with the same user. Enable tailnet HTTPS and MagicDNS. No public inbound port is needed.
3. Build the native client. For [Android](android/) use JDK 21, Android SDK 37.0 and `cd android && ./gradlew :app:assembleDebug`. Install `app/build/outputs/apk/debug/app-debug.apk`. For [iPhone](ios/README.md) open `ios/DiveRelay.xcodeproj` in Xcode, select your signing team and run on the device.
4. From the repository root, run the Mac host in meter mode. Scan its QR code **inside the app** or paste the full link. Use paste if the Android system scanner is unavailable. Keep the QR and link private.

```sh
git clone https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./run.sh --list
./run.sh --tailnet --audio meter
```

### Pair once before leaving home

Start in **Tailscale mode** to save a Mac address reachable from cellular networks. Try a connection with Wi-Fi off before leaving. Keep the Mac awake, unlocked and the host running. The Mac can only share an available display. This app cannot unlock the Mac, start Skydive remotely, or wake a sleeping host.

- The five-minute QR is only for adding a device. Subsequent connections sign a fresh challenge using a private key in Android Keystore or the iPhone Keychain. The Mac stores the public key. One active viewer at a time.
- After disconnect, the host waits for the next session. Reopen the app and tap Connect. Brief drops trigger bounded retries with the microphone off. An intentional disconnect stops retries.
- To restart without accepting new devices, use `./run.sh --tailnet --standby --audio meter` with the same hostname and port. The default is 8443. If a name fails to connect, verify the hostname resolves to the Mac's Tailscale address on the phone. Don't disable TLS verification.
- Revoke all phones from another Mac terminal with `./run.sh --revoke-all`. This invalidates their keys and ends active streams. Stop the host with Ctrl+C. Protect the Mac device registry and LAN key in `~/Library/Application Support/Skydive Mobile/`.
- For same-network testing, use `./run.sh --lan` or specify `--lan 192.168.1.2`. Scan only your own Mac's QR. It includes the SHA-256 fingerprint of the Mac's local certificate, verified inside the app. Changing the LAN address or certificate requires fresh pairing. A LAN address alone won't work from outside your network.
- [Tailscale](https://tailscale.com/docs/reference/connection-types) handles private routing and may relay traffic. The project does not operate a public rendezvous or relay service.

| Mac option | Behavior |
| --- | --- |
| `--audio off` | View only |
| `--audio meter` | Show input level on the phone, without playing or forwarding audio |
| `--audio blackhole` | Send audio only to a detected BlackHole 2ch output |
| `--display 2` | Select an ID printed by `--list` |
| `--width 1280 --mbps 6` | Reduce load on constrained links. Default width 1920, target 12 Mbps, aspect ratio preserved |

### Try voice control after the meter works

Install [BlackHole 2ch](https://github.com/ExistentialAudio/BlackHole) separately. Check that macOS Sound **output** is your usual speakers or headphones. Select BlackHole 2ch as **input** for Skydive or as the Mac default input before starting its voice session. Changing system input may affect other apps. Close other recording apps while testing.

Restart the host with `./run.sh --tailnet --audio blackhole` and reconnect with the saved device. Open Skydive and start voice mode on the Mac. Test with a harmless instruction in an empty document. Confirm the physical Mac microphone cannot hear you. Restore your previous input after testing.

**Releasing the phone button only ends phone audio.** End listening and cancel any running actions separately on the Mac. Skydive can continue to use time while listening in silence. Ctrl+C ends the bridge. If the Mac is unattended, stay in meter mode until you have tested recovery.

### Transport and privacy

- ScreenCaptureKit → VideoToolbox H.264 → secure WebSocket → Android MediaCodec or iOS AVSampleBufferDisplayLayer. In-flight frames are bounded. The host requests a fresh keyframe after skipping dependent frames.
- Audio uses 10 ms packets of 48 kHz mono PCM. Press IDs, sequence numbers, recent heartbeat tokens and a short playback buffer limit stale audio. No remote keyboard, shell, automatic permission approval, or persistent recording.
- The host checks the Tailscale identity in Serve mode. A trusted LAN HTTPS endpoint also works with `--hostname mac.example.org --bind <LAN_IP> --cert <chain.pem> --key <private.key>`. Without HTTPS the server binds only to loopback. Both mobile clients use the same native WebSocket protocol.
- These protections apply to the bridge. Skydive separately processes your screen and microphone under your ChatGPT account.

### Android USB test

Use a trusted Android development device with USB debugging enabled. Run `adb reverse tcp:8443 tcp:8443`, then `./run.sh --usb --audio meter`. Scan the loopback QR in Skydive Mobile. Only loopback is allowed without TLS. When finished, stop the host and run `adb reverse --remove tcp:8443`.
