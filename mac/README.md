# Mac host guide

**English** · [简体中文](README.zh-CN.md) · [Home](../README.md) · [Illustrated setup guide](../GETTING_STARTED.en.md) · [Release notes](../RELEASE_NOTES.en.md)

Use the Mac menu bar to choose a display, manage paired phones and route Android audio into Skydive.

**Language.** Use the globe at the top of the Mac panel to select English, Simplified Chinese or System Default. The guide and controls update immediately.

## Install and pair

Use an Apple silicon Mac running macOS 14 or later and a phone running Android 10 or later. **iOS is coming soon.**

1. [Download the Mac PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Mac-arm64.pkg) or [build from source](#build-from-source). The release app is ad hoc signed and has not been notarized by Apple. [Verify the checksum](../RELEASE_NOTES.en.md#verify-your-download). If macOS asks you to verify the developer, follow [Apple's instructions](https://support.apple.com/en-us/102445) for opening a trusted installer in **System Settings → Privacy & Security → Open Anyway**.
2. Keep **Skydive Mobile Mic** selected to use the phone as a microphone. Approve installation with an administrator account. You can open the app immediately, without restarting your Mac. For viewing or audio metering only, deselect the microphone under **Customize**.
3. Open **Applications → Skydive Mobile**. In the first guide screen, click **Allow Screen Recording** on the left. Enable Skydive Mobile in **Privacy & Security → Screen & System Audio Recording**. If macOS prompts you, quit and reopen just the app, then click **Check Again**.
4. Choose a network and display, then select **Meter** for phone audio. Click **Start Host**. When the host is ready, click **Add Phone** on the left.
5. [Install the Android APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Android.apk). Tap **Scan QR Code** on your phone and scan the code on the Mac. Check the address and tap **Connect**. Each phone needs its own code, valid once for five minutes.

<p align="center">
  <img src="../assets/en/host.png" width="365" alt="Host tab with display and audio choices below Start Host">
  <img src="../assets/en/add.png" width="365" alt="Waiting for phone with Add Phone on the left and Stop Host on the right">
</p>

Close the panel to leave the host running. The double chevron in the menu bar brings it back. A green dot indicates screen sharing and an orange dot indicates incoming audio.

When a setup error appears, select **View setup guide** to open the relevant screenshot, permission details and recovery steps.

## Choose a network and video quality

**Same Network** works over your home Wi-Fi. Select **Same Network** in the **Connection** row on the Host tab. Allow local network access when prompted. Pair again after a change to the Mac's local address.

**Tailscale** connects over cellular or another Wi-Fi network and supports signing in to a locked Mac. Choose the left option in the **Connection** row.

1. [Install Tailscale](https://tailscale.com/download) on the Mac and phone. Sign in with the same account and connect both devices.
2. Open the [DNS console](https://login.tailscale.com/admin/dns), enable **MagicDNS**, then enable [HTTPS Certificates](https://tailscale.com/docs/how-to/set-up-https-certificates). Make sure the [Tailscale command-line tool](https://tailscale.com/docs/reference/tailscale-cli) is installed on the Mac.
3. Start the host and pair using the new code. The host reads its current HTTPS hostname from Tailscale at startup. It uses private HTTPS port 8443. If the port is busy, check for a second host or an existing Tailscale Serve route on that port.

**Direct IP** works with Tailscale or Headscale without MagicDNS or Serve. Use the same personal account on both devices. Leave the address blank for automatic detection or enter the Mac’s Tailscale IPv4 from its menu bar. Choose **Start Host → Add Phone** and scan the new code to pin the certificate. The phone must be able to reach the Mac on TCP 8443 within the private network. Unlock the Mac locally before connecting.

If macOS asks whether **RelayHost.app** can accept incoming connections, choose **Allow**. RelayHost is the phone connection helper. To change a previous choice, go to **System Settings → Network → Firewall → Options** and allow incoming connections for RelayHost or Skydive Mobile. Keep the firewall on.

**To switch displays or adjust quality**, end listening first and click **Stop Host**. Choose **Host → Display** or **Settings → Video width**, then start the host again.

| Video width | Target rate | Best for |
| --- | --- | --- |
| 1280 | 6 Mbps | Cellular or uneven connections |
| 1920 | 12 Mbps | Everyday viewing and clicks |
| 2560 | 22 Mbps | Fine text and charts |
| 3024 | 32 Mbps | Detailed desktop on a fast connection |

### When a stream stops

If the network drops while you watch, Android stops sending sound and pauses on the last frame. Tap **Reconnect** to resume manually or **Return Home** to leave. Switching apps stops the stream. Android tries to resume a live session when you come back. If you left the connection-lost screen, you return to the home screen instead. Locking the Mac or revoking the phone clears the picture.

## Set up voice and clicks

<p align="center">
  <img src="../assets/en/mic.png" width="365" alt="Host tab showing Phone Mic and Use Phone as Mac Input">
  <img src="../assets/en/access.png" width="365" alt="Settings tab with five switches and shortcuts to macOS permissions">
</p>

| To enable | On the Mac |
| --- | --- |
| Desktop viewing | In **Settings**, click **System Settings** beside screen recording and enable Skydive Mobile. |
| Phone audio | Stop the host, select **Phone Mic**, start the host and click **Use Phone as Mac Input**. |
| Voice commands | Turn on the third switch, **Allow paired phones to send Skydive shortcuts**. Grant [Accessibility access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) to Skydive Mobile. |
| Virtual mouse | Grant Accessibility and enable **Allow mouse control from paired phones**. |
| Automatic startup | Turn on the first switch, **Launch at login**, and start the host. Approve it in Login Items if prompted. |
| Skydive at startup | Turn on the second switch, **Open Skydive when the host starts**. Start listening when you are ready. |
| Automatic audio routing | With the host stopped, turn on the fifth switch to switch the Mac input automatically in Phone Mic mode. This also affects other apps that use the system input. |

### Check the microphone

Start with **Meter** and hold **Test Mic** on Android. After granting microphone access, press again and speak. When the level rises, switch to **Phone Mic** as shown above. Choose **Off** for viewing alone.

The host detects Skydive Mobile Mic at startup. If you installed the component and the device is missing, go to step 4 of **Setup Guide** and click **Check Again**. End any calls or recordings, stop the host and choose **Refresh Audio Service** if needed. The refresh briefly interrupts Mac audio.

**Virtual mouse.** Grant Accessibility on the Mac and enable **Allow mouse control from paired phones**. Tap **Control** and slide one finger to move the pointer. Tap anywhere to click at the pointer, or hold and slide to drag. Lift to release. Use two fingers to pan or zoom. Tap **Exit Control** to return to viewing.

### Talk to Skydive

**Voice modes.** Choose **Phone Mic** on your Mac. On Android, tap the waveform to switch between Push to Talk and Live Mic. Hold to speak and release to mute, or tap **Start mic** for continuous audio. Tap the red button to mute. The microphone stays below the desktop. Each connection starts muted.

Open [ChatGPT for Mac](https://chatgpt.com/download/), sign in and select [Skydive](https://learn.chatgpt.com/docs/features/skydive) beside your profile. Follow the prompts to grant ChatGPT screen recording, computer control and microphone access. Set both the Mac and Skydive inputs to **Skydive Mobile Mic**. Keep your usual speakers or headphones as output.

1. Check your global shortcut assignments on the Mac. On Android, tap the picture and open the **Skydive** menu at the upper left. Choose **Start Listening**, the second item. The host sends Option + Space once.
2. When the Skydive panel shows that it is listening, hold the talk button and speak. Release it to mute the phone.
3. Choose **End Listening**, the third item. The host sends Shift + Command + Period once. Check the listening state on the Mac and end the session in Skydive if needed. Use **Stop** in Skydive to cancel a running action.
4. Confirm that listening has ended, then select **Stop Host**. Restore the previous input now or keep Phone Mic selected and use **Settings → Restore Input** later.

## Sign in to a locked Mac

Set up remote access while you are beside the Mac. Pair over Tailscale and keep the Mac awake with your user signed in. After a restart, unlock it locally first.

1. Choose **Remote Login → Open Sharing Settings** in the host. In **System Settings → General → Sharing**, enable [Screen Sharing](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac).
2. Click the info button beside Screen Sharing. Set **Allow access for** to **Only these users** and add just your Mac account. Use Mac account authentication. Limit access to trusted networks and leave public port forwarding and shared VNC passwords off.
3. Return to the host and choose **Check Again** on the right. Before leaving home, switch your phone to cellular and test the connection.
4. When Android receives a lock notice, it clears the picture and stops sending audio. Tap **Connect Mac** or **Check & Reconnect**, then choose **Sign In to Mac**.
5. Verify the hostname and sign in with the same Mac account that runs Skydive. Choose the current desktop. If the lock screen appears, finish signing in there. HD resumes automatically after unlock. You can also select **Resume HD**.

<p align="center"><img src="../assets/en/remote.png" width="410" alt="Remote Login tab with Open Sharing Settings on the left and Check Again on the right"></p>

The built-in viewer keeps a read-only Screen Sharing connection open during HD playback. Disconnecting or switching apps closes that connection and may lock the Mac again. Reconnecting starts with the phone muted.

### Use another viewer

If your Mac requests a different sign-in method, open **Other Viewers** on Android. Choose a compatible client such as [AVNC](https://f-droid.org/packages/com.gaurav.avnc/) or [bVNC](https://play.google.com/store/apps/details?id=com.iiordanov.freebVNC). For manual setup, copy the paired hostname, use port 5900 and choose Mac user authentication.

Sign in to your current desktop, return to Skydive Mobile and tap **Check & Reconnect** as needed. If sign-in times out, check that both apps are up to date and select **Check & Reconnect**.

**Close any separate Screen Sharing session in its viewer when you finish.** Revoking a phone ends its stream and in-app sign-in authorization. Close external viewer sessions separately.

## Manage paired phones

With the host running, open **Phones**, the second tab, to add a phone or revoke access. One phone can watch at a time. To switch, tap **Disconnect** on the current phone.

For a lost phone, revoke that device on the Mac. **Revoke All Pairings** requires every phone to pair again. **Forget This Mac** on Android clears the local pairing on that phone only.

## Build from source

Install [Xcode](https://developer.apple.com/xcode/) and [uv](https://docs.astral.sh/uv/getting-started/installation/) on an Apple silicon Mac. Use the [v0.4.5 source](https://github.com/kisara115522/Skydive-Mobile/tree/v0.4.5) to match the release.

```sh
git clone --branch v0.4.5 https://github.com/kisara115522/Skydive-Mobile.git
cd Skydive-Mobile
./mac/build.sh
```

The build uses the locked Python 3.13 environment and writes the PKG to a fresh `.build/macos.*` directory. Look for the final `Package` line. The installer places the app at `/Applications/Skydive Mobile.app` and the audio device at `/Library/Audio/Plug-Ins/HAL/SkydiveMobileMic.driver`.

<details>
<summary>Packaging, signing and tests</summary>

To bundle the PKG and offline setup guide in a disk image, run `python3 mac/DiskImage.py "/path/to/installer.pkg"`. The DMG appears next to the installer.

Set `APP_SIGN_ID` to choose a local signing identity. For distribution, follow [Apple's notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution). Supply the Developer ID Application identity, Developer ID Installer identity and notary profile through `APP_SIGN_ID`, `PKG_SIGN_ID` and `NOTARY_PROFILE` respectively.

The build runs host unit tests, an isolated audio driver loopback, signature checks, pairing code rotation and installer choice checks. For the phone test, follow [voice setup](../GETTING_STARTED.en.md#voice-setup).

</details>

<details>
<summary>Command-line host and debugging</summary>

Stop the menu bar host before running these commands from the repository root. For Skydive commands and desktop clicks, use the menu bar host.

```sh
./run.sh --list
./run.sh --tailnet --audio meter
```

| Option | Purpose |
| --- | --- |
| `--lan` or `--lan 192.168.1.2` | Select the local network address automatically or specify one |
| `--tailnet --standby` | Accept paired phones only |
| `--display 2` | Select a display ID from `--list` |
| `--width 1280 --mbps 6` | Set video width and target bitrate |
| `--audio off`, `meter`, `mobile`, `blackhole` | Choose view only, level meter, built-in phone microphone or BlackHole 2ch |
| `--hostname mac.example.org --bind <LAN_IP> --cert <chain.pem> --key <private.key>` | Use your own HTTPS certificate and hostname |
| `--revoke-all` | Revoke every phone pairing |

For Android USB debugging, use `adb reverse tcp:8443 tcp:8443`, then start `./run.sh --usb --audio meter`. Stop the host with Ctrl+C and run `adb reverse --remove tcp:8443` to close the forwarding rule.

The host uses ScreenCaptureKit and VideoToolbox for H.264 video. A secure WebSocket carries video and 48 kHz mono audio. The virtual microphone loops audio through memory. Keep the pairing keys and local certificates in `~/Library/Application Support/Skydive Mobile/` private.

</details>
