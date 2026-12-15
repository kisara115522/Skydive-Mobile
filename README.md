# Skydive Remote Mobile · DiveRelay

**Watch your Mac and talk to ChatGPT Skydive from Android or iPhone.** DiveRelay is an independent prototype, unaffiliated with OpenAI. It streams the Mac desktop to a native phone app. Hold to send your voice to a virtual microphone on the Mac, where you start [Skydive](https://learn.chatgpt.com/docs/features/skydive) yourself.

手机看 Mac 实时桌面，按住说话。竖屏完整显示，横屏自动适配，也可以手动切换。双击或双指放大，让 Mac 重新采集局部区域。触摸只改变观看范围，不会点击 Mac 上的内容。

> **Early testing.** Android 15 emulator displayed a live Mac desktop. The iOS simulator passed a synthetic video and audio loopback. Physical phone latency, real microphone input, and Skydive acting on the forwarded voice still need validation. No App Store or Play Store release.

## Quick start

1. On the Mac, install Xcode command line tools and [uv](https://docs.astral.sh/uv/). Grant Screen Recording to the launching terminal. The Mac must be awake and unlocked. Use non-sensitive content while testing.
2. Sign in to [Tailscale](https://tailscale.com/docs/features/tailscale-serve) on both devices with the same user. Enable tailnet HTTPS and MagicDNS. No public inbound port is needed.
3. Build the native client. For [Android](android/) use JDK 21, Android SDK 37.0 and `cd android && ./gradlew :app:assembleDebug`. Install `app/build/outputs/apk/debug/app-debug.apk`. For [iPhone](ios/README.md) open `ios/DiveRelay.xcodeproj` in Xcode, select your signing team and run on the device.
4. From the repository root, run the Mac host in meter mode. Scan its QR code **inside the app** or paste the full link. Use paste if the Android system scanner is unavailable. Keep the QR and link private.

```sh
git clone https://github.com/kisara115522/Skydive-Remote-Mobile.git
cd Skydive-Remote-Mobile
./run.sh --list
./run.sh --tailnet --audio meter
```

The pairing link expires in five minutes and works once. The host turns off after disconnect. Restart it for a new link. The default private HTTPS port is 8443. Use a free port with `--port`. If a name fails to connect, verify the hostname resolves to the Mac's Tailscale address on the phone. Don't disable TLS verification.

| Mac option | Behavior |
| --- | --- |
| `--audio off` | View only |
| `--audio meter` | Show input level on the phone, without playing or forwarding audio |
| `--audio blackhole` | Send audio only to a detected BlackHole 2ch output |
| `--display 2` | Select an ID printed by `--list` |
| `--width 1280 --mbps 6` | Reduce load on constrained links. Default width 1920, target 12 Mbps, aspect ratio preserved |

### Try voice control after the meter works

Install [BlackHole 2ch](https://github.com/ExistentialAudio/BlackHole) separately. Check that macOS Sound **output** is your usual speakers or headphones. Select BlackHole 2ch as **input** for Skydive or as the Mac default input before starting its voice session. Changing system input may affect other apps. Close other recording apps while testing.

Run `./run.sh --tailnet --audio blackhole` and pair again. Open Skydive and start voice mode on the Mac. Test with a harmless instruction in an empty document. Confirm the physical Mac microphone cannot hear you. Restore your previous input after testing.

**Releasing the phone button only ends phone audio.** End listening and cancel any running actions separately on the Mac. Skydive can continue to use time while listening in silence. Ctrl+C ends the bridge. If the Mac is unattended, stay in meter mode until you have tested recovery.

### Transport and privacy

- ScreenCaptureKit → VideoToolbox H.264 → secure WebSocket → Android MediaCodec or iOS AVSampleBufferDisplayLayer. In-flight frames are bounded. The host requests a fresh keyframe after skipping dependent frames.
- Audio uses 10 ms packets of 48 kHz mono PCM. Press IDs, sequence numbers, recent heartbeat tokens and a short playback buffer limit stale audio. No remote keyboard, shell, automatic permission approval, or persistent recording.
- The host checks the Tailscale identity in Serve mode. A trusted LAN HTTPS endpoint also works with `--hostname mac.example.org --bind <LAN_IP> --cert <chain.pem> --key <private.key>`. Without HTTPS the server binds only to loopback. The mobile clients use the native socket protocol. WebRTC is experimental.
- These protections apply to the bridge. Skydive separately processes your screen and microphone under your ChatGPT account.

### Android USB test

Use a trusted Android development device with USB debugging enabled. Run `adb reverse tcp:8443 tcp:8443`, then `./run.sh --audio meter`. Scan the loopback QR in DiveRelay. Only loopback is allowed without TLS. When finished, stop the host and run `adb reverse --remove tcp:8443`.
