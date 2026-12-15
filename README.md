# Skydive Mobile

> **0.4 experimental mobile branch** · Built-in Mac sign-in is being tested. Version 0.3 and the external viewer paths remain available. The 0.3 Mac host works with these clients.

**Watch your Mac and talk to ChatGPT Skydive from Android or iPhone.** Skydive Mobile is an independent prototype, unaffiliated with OpenAI. It streams the Mac desktop to a native phone app. The menu bar host can open [Skydive](https://learn.chatgpt.com/docs/features/skydive) on demand and route push-to-talk audio through the included virtual microphone.

出门前扫码配对一次，之后用蜂窝网络或外面的 Wi-Fi 打开 App，点「连接 Mac」。两端保持同一 Tailscale 账号在线，Mac 保持唤醒并运行主机。需要在外面登录已锁定的 Mac，请提前完成[屏幕共享设置](mac/README.md#锁屏后远程登录)。手机看实时桌面，按住说话。竖屏完整显示，横屏自动适配，也可以手动切换。双击或双指放大，让 Mac 重新采集局部区域。连接时保持竖屏首页，画面就绪后才会进入播放器。横屏自动收起工具栏，支持语音时，正中保留半透明说话按钮。默认轻点画面切换工具栏。需要单击桌面时，在 Mac 主机「设置」开启「允许已配对手机点击共享屏幕」，再点手机上的「操控」。

> **Early testing.** Android 15 emulator displayed a live Mac desktop. The iOS simulator passed a synthetic video and audio loopback. Physical phone latency, real microphone input, and Skydive acting on the forwarded voice still need validation. No App Store or Play Store release.

<p align="center">
  <img src="assets/android.png" height="422" alt="Android pairing screen">
  &nbsp;&nbsp;
  <img src="assets/iphone.png" height="422" alt="iPhone pairing screen">
</p>

## Mac menu bar app

<p align="center"><img src="assets/mac.png" width="428" alt="Skydive Mobile host settings on Mac"></p>

[Mac 安装和使用说明](mac/README.md) · [iPhone 使用说明](ios/README.md)

The Apple Silicon installer contains the menu bar app, its private runtime, and an optional Core Audio device called **Skydive Mobile Mic**. The driver is developed in this repository and requires an administrator and a restart. You can skip it when testing screen sharing and audio levels. No separate BlackHole install is needed for the bundled route.

To build a local test package, clone this repo on an Apple Silicon Mac and run `./mac/build.sh` with Xcode command line tools and [uv](https://docs.astral.sh/uv/). The script prints the output path. Local development packages are not notarized distribution builds. You do not need Python or Xcode at runtime with the packaged app.

## Quick start

1. Install the Mac host, open Skydive Mobile and grant Screen Recording. The Mac must be awake and unlocked. Complete the first launch of Skydive in ChatGPT on the Mac. Use non-sensitive content while testing.
2. Sign in to [Tailscale](https://tailscale.com/docs/features/tailscale-serve) on both devices with the same user. Enable tailnet HTTPS and MagicDNS. No public inbound port is needed.
3. Build the native client. For [Android](android/) use JDK 21, Android SDK 37.0 and `cd android && ./gradlew :app:assembleDebug`. Install `app/build/outputs/apk/debug/app-debug.apk`. For [iPhone](ios/README.md) open `ios/DiveRelay.xcodeproj` in Xcode, select your signing team and run on the device.
4. Select **外出 · Tailscale** and **仅测音**, then click **启动主机 → 添加手机**. In the mobile app, scan the QR code, select a saved image with **从相册识别**, or paste the complete link. Images are decoded locally. Confirm the Mac address and keep the link private.
5. Once connected, tap **Skydive → 打开 Skydive**. Voice start/end controls require Mac Accessibility permission, an identifiable Skydive button, and for starting voice, the phone mic as the default input. Only commands from the authenticated active viewer are accepted. Review the actual screen to confirm each action.

### If the Mac locks while you are away

Screen and microphone streaming stop on lock. A paired phone can still check the Mac’s status. New enrollment is suspended. Remote desktop login requires setup **on the Mac before leaving**.

1. In the Mac host, open **远程登录** → **打开共享设置**. Turn on [Apple Screen Sharing](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac) for your own Mac user only. Restrict access to trusted networks. Do not expose port 5900 publicly or enable a shared legacy VNC password.
2. Open the paired Mac in the phone app. The **在 App 内登录** option is only available after the paired host confirms a locked session, Screen Sharing and Tailscale. Verify the Mac’s name before continuing. The [offline login component](shared/login/) connects directly to that Mac’s screen-sharing service. It does not use an external website or require a separate VNC app.
3. Use the Mac user who already has Skydive open. The Mac may also show its lock window after the first prompt. Select the current desktop. The app checks for HD playback once after authentication. If macOS needs another login, complete it in the shared desktop and tap **检查并切回高清**. The normal host rechecks the paired device and waits for a decoded video frame. The desktop connection stays open in read-only mode until disconnect. Going to the background closes the built-in session. A Mac may relock on disconnect.
4. If your Mac does not support the offered authentication method, use the original external viewer option. Android can open AVNC or bVNC. iPhone can open a [saved Screens 5 connection](https://help.edovia.com/en/screens-5/features/url-schemes). Do not enable weak VNC passwords to work around an incompatibility.

The offline component, protocol guardrails and reconnect states were tested with synthetic peers. Real Mac account login, sharing the original desktop and maintaining it through the H.264 handoff still need physical-device testing. The system service indicator cannot confirm account permissions, viewer compatibility, or external reachability. Test with cellular data before relying on this away from home. This flow does not handle shutdown, a sleeping host, or FileVault preboot.

### Touch and voice controls

- The home screen stays in portrait during retries. The player appears when video is ready. Landscape hides the toolbars and keeps push-to-talk centered when audio is available. Tap the picture to bring the toolbars back.
- To allow left clicks, grant Accessibility to Skydive Mobile on the Mac, turn on **允许已配对手机点击共享屏幕** in host settings, then select **操控** on the phone. In this mode a single tap inside the picture clicks on the shared display. Tap **退出操控** to return to viewing. Zoom and pan still change the view. Use this only with trusted paired devices.
- **开始监听** can bring up a hidden Skydive panel. **⌥ 空格** sends one global Option-Space keystroke. Check your Mac shortcut assignment first. It may toggle a panel or run another shortcut. Check the screen after sending it. The command requires Skydive to be running and the phone mic selected.
- Use matching builds from this branch for desktop clicks and the shortcut. Older hosts may ignore these requests.

### Optional command-line host

Use this instead of the menu bar host for development. The CLI streams and handles pairing but does not expose the Skydive menu. Install Xcode tools and uv to use it.

```sh
git clone https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./run.sh --list
./run.sh --tailnet --audio meter
```

### Pair once before leaving home

Start in **Tailscale mode** to save a Mac address reachable from cellular networks. Try a connection with Wi-Fi off before leaving. Keep the Mac awake with the host running. Only an unlocked, logged-in session can stream or run Skydive actions. The app cannot wake a sleeping Mac or enter your password.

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
| `--audio mobile` | Write to the bundled Skydive Mobile Mic after installing the driver |
| `--audio blackhole` | Optional compatibility with an existing BlackHole 2ch device |
| `--display 2` | Select an ID printed by `--list` |
| `--width 1280 --mbps 6` | Reduce load on constrained links. Default width 1920, target 12 Mbps, aspect ratio preserved |

### Try voice control after the meter works

With the driver installed, stop the host, select **手机麦克风**, and restart the host. Switch Mac Sound **input** to **Skydive Mobile Mic** and keep **output** on your usual speakers or headphones. You can opt into automatic input switching in settings. This may affect other apps.

Reconnect with your saved device. Check Skydive's microphone and try a harmless instruction in a disposable document. Confirm the physical Mac microphone cannot hear you. End listening before restoring the previous input. The driver has passed isolated plug-in tests, but real HAL loading and voice control must still be verified on the target Mac.

**Releasing the phone button only ends phone audio.** End listening and cancel any running actions separately on the Mac. Skydive can continue to use time while listening in silence. Ctrl+C ends the bridge. If the Mac is unattended, stay in meter mode until you have tested recovery.

### Transport and privacy

- ScreenCaptureKit → VideoToolbox H.264 → secure WebSocket → Android MediaCodec or iOS AVSampleBufferDisplayLayer. In-flight frames are bounded. The host requests a fresh keyframe after skipping dependent frames.
- Audio uses 10 ms packets of 48 kHz mono PCM. Press IDs, sequence numbers, recent heartbeat tokens and a short playback buffer limit stale audio. The menu bar host accepts the fixed shortcut and optional desktop clicks. The streaming protocol has no free-form keyboard input, shell, automatic permission approval, or persistent recording.
- The host checks the Tailscale identity in Serve mode. A trusted LAN HTTPS endpoint also works with `--hostname mac.example.org --bind <LAN_IP> --cert <chain.pem> --key <private.key>`. Without HTTPS the server binds only to loopback. Both mobile clients use the same native WebSocket protocol.
- These protections apply to the bridge. Skydive separately processes your screen and microphone under your ChatGPT account.

### Android USB test

Use a trusted Android development device with USB debugging enabled. Run `adb reverse tcp:8443 tcp:8443`, then `./run.sh --usb --audio meter`. Scan the loopback QR in Skydive Mobile. Only loopback is allowed without TLS. When finished, stop the host and run `adb reverse --remove tcp:8443`.
