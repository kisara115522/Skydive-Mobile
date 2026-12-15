# From installation to your first conversation

**English** · [简体中文](GETTING_STARTED.md) · [Home](README.md) · [Mac host guide](mac/README.md) · [Release notes](RELEASE_NOTES.en.md)

Finish steps 1–3 to see your Mac on Android. Continue through steps 4–5 to talk to Skydive. For access over cellular, choose [Tailscale](#away-from-home) before you pair.

**Language.** The apps follow the system language by default. On the Mac, select the globe at the top of the panel. On Android, select Language at the bottom of the home screen. Choose English, Simplified Chinese or System Default on each device.

<p align="center"><img src="assets/en/tutorial.png" height="385" alt="Android Setup Guide in English"></p>

## 1. Install both apps and share your screen

| Platform | What to do |
| --- | --- |
| [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Mac-arm64.pkg) | On an Apple silicon Mac running macOS 14 or later, open the package. Keep **Skydive Mobile Mic** selected for voice. To view the desktop or test audio only, choose **Customize** and deselect the microphone. |
| [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.5/Skydive-Mobile-0.4.5-Android.apk) | On Android 10 or later, open the APK and tap **Install**. If prompted, enable **Allow from this source** for the browser or file manager you used, then return to the installer. You can turn it off again afterward. [Android installation help](https://support.google.com/android/answer/9457058?hl=en) |
| iOS | **Coming soon** |

The Mac app is ad hoc signed and has not been notarized by Apple. [Verify the package](RELEASE_NOTES.en.md#verify-your-download) before opening it. If macOS asks you to verify the developer, review [Apple's guidance](https://support.apple.com/en-us/102445). For a package you trust, open **System Settings → Privacy & Security** and select **Open Anyway**.

The microphone installs without restarting your Mac. Open the app as soon as the installer finishes.

1. Open **Applications → Skydive Mobile**. In the first setup screen, select **Allow Screen Recording**, the left button under the permission instructions.
2. In **System Settings → Privacy & Security → Screen & System Audio Recording**, enable **Skydive Mobile**. Some versions of macOS call this **Screen Recording**. [Apple screen recording settings](https://support.apple.com/guide/mac-help/control-access-screen-system-audio-recording-mchld6aa7d23/mac)
3. If macOS asks you to quit and reopen the app, do so. Choose **Check Again** on the right. Once the permission shows a checkmark, select **Next**.

<p align="center"><img src="assets/en/step-0.png" width="410" alt="Step one of the Mac setup guide with Allow Screen Recording on the left and Check Again on the right"></p>

Close the window whenever you like. The double chevron in the Mac menu bar reopens it.

## 2. Choose a network and display

**At home**, connect both devices to the same Wi-Fi network and choose **Same Network**. Grant local network access when prompted. The Mac setup guide includes a shortcut to this permission below the network selector.

### Away from home

[Install Tailscale](https://tailscale.com/download) on both devices. Sign in with the same account on the same private network, approve the VPN configuration and confirm both devices show **Connected**. This lets the phone reach the Mac over cellular or a different Wi-Fi network. Open **Connection guide** on your Mac to choose a route.

**Direct IP** works with Tailscale or Headscale without MagicDNS or Serve. Use the same personal account on both devices. Leave the address blank for automatic detection or enter the Mac’s Tailscale IPv4 from its menu bar. Choose **Start Host → Add Phone** and scan the new code to pin the certificate. The phone must be able to reach the Mac on TCP 8443 within the private network. Unlock the Mac locally before connecting.

**Tailscale hostname** supports signing in to a locked Mac. Select **Tailscale** on your Mac.

1. Open the [DNS console](https://login.tailscale.com/admin/dns) for the active network. Enable **MagicDNS**.
2. Under **HTTPS Certificates**, select **Enable HTTPS**. When a certificate is issued, the device’s DNS name appears in a public certificate log. [Rename sensitive devices before enabling HTTPS](https://tailscale.com/docs/how-to/set-up-https-certificates).
3. Start the host. If it still asks for HTTPS, check that the Mac and browser are using the same network account and that [Serve](https://tailscale.com/docs/features/tailscale-serve) is available. On [Headscale](https://headscale.net/stable/about/features/), select **Use Direct IP**. For either route, the Mac needs the [Tailscale command-line tool](https://tailscale.com/docs/reference/tailscale-cli).

<p align="center">
  <img src="shared/guide/en/tailscale.png" width="48%" alt="Tailscale setup with DNS controls">
  <img src="shared/guide/en/direct.png" width="48%" alt="Direct IP with automatic detection or a manual Mac IPv4">
</p>

If macOS asks whether **RelayHost.app** can accept incoming connections, choose **Allow**. RelayHost is the phone connection helper. To change a previous choice, go to **System Settings → Network → Firewall → Options** and allow incoming connections for RelayHost or Skydive Mobile. Keep the firewall on.

### Start the host

Select the **Display** that shows Skydive. For **Phone audio**, choose **Meter**, the first option. Click **Start Host**, then **Add Phone** when the status changes to **Waiting for phone**.

In the setup guide, choose the network on step 2 and start the host on step 3. The **Host** tab shown below puts both choices in one panel. On that tab, **Same Network** is on the right and **Tailscale** is on the left.

<p align="center">
  <img src="assets/en/host.png" width="365" alt="The Host tab with connection, display, phone audio and the Start Host button">
  <img src="assets/en/add.png" width="365" alt="The running Mac host with Add Phone on the left">
</p>

## 3. Pair your phone

Leave the code window open on the Mac. On Android, select **Scan QR Code**, the large mint button. Scan the code on your own Mac, confirm its address and tap **Connect**. The code pictured below is an example.

<p align="center">
  <img src="assets/en/pair.png" height="315" alt="Mac pairing window with a sample code and countdown">
  <img src="assets/en/android.png" height="315" alt="Android home screen with Scan QR Code, Choose Image and Paste Link">
</p>

Scanning uses Google Play services. The two smaller buttons below the scan button offer alternatives.

- **Choose Image** on the left. Privately transfer a screenshot containing one complete pairing code to your phone, select the image and check the Mac address.
- **Paste Link** on the right. Select **Copy Pairing Link** at the bottom left of the Mac window. Send the full link privately to your own phone, copy it and tap **Paste Link**.

Each code works once and expires after five minutes. For a fresh one, select **Add Phone** again. Keep pairing links and screenshots private.

**The desktop appears once pairing is complete.** Next time, tap **Connect Mac** on the Android home screen. You can pair multiple phones and use one at a time. To switch phones, tap **Disconnect** on the current one first.

## Voice setup

### 4. Test the microphone and switch the Mac input

1. Hold your phone upright. Tap **Test Mic** at the bottom center and grant microphone access. Hold the button again and speak. The level should rise as you talk.
2. On the Mac, step 4 of the setup guide lets you stop the host and restart it with the phone microphone. On the **Host** tab, select **Stop Host**, choose **Phone Mic** in the middle of the audio row, then select **Start Host**.
3. Click **Use Phone as Mac Input** below the audio choices. Open **System Settings → Sound**. Set **Input** to **Skydive Mobile Mic** and keep your usual speakers or headphones for **Output**.
4. On Android, tap **Reconnect** if the player is paused or **Connect Mac** from home. The talk button now reads **Hold to Talk**.

<p align="center"><img src="assets/en/mic.png" width="410" alt="Phone Mic selected on the Mac with the input switch directly underneath"></p>

### 5. Start a conversation

**Voice modes.** Choose **Phone Mic** on your Mac. On Android, tap the waveform to switch between Push to Talk and Live Mic. Hold to speak and release to mute, or tap **Start mic** for continuous audio. Tap the red button to mute. The microphone stays below the desktop. Each connection starts muted.

1. Sign in to [ChatGPT for Mac](https://chatgpt.com/download/) and open [Skydive](https://learn.chatgpt.com/docs/features/skydive) next to your profile. When prompted, allow ChatGPT to see the screen, control the Mac and use the microphone. Confirm that Skydive uses **Skydive Mobile Mic**.
2. In step 5 of the Skydive Mobile setup guide, click **Accessibility** on the left. Under **System Settings → Privacy & Security → Accessibility**, enable **Skydive Mobile**. Back in the guide, turn on **Allow paired phones to send Skydive shortcuts**. The same option is the third switch in the **Settings** tab.
3. Check your Mac shortcut assignments. **Start Listening** sends Option + Space once. **End Listening** sends Shift + Command + Period once.
4. On Android, tap the picture. Open **Skydive** at the upper left and choose **Start Listening**, the second item. When the Mac panel shows that Skydive is listening, hold the talk button and try asking, “What's on my screen?”
5. Release to mute the phone. Select **End Listening**, the third menu item. **Confirm that listening has ended before stopping the host or restoring the previous Mac input.** To cancel an action already in progress, use **Stop** in Skydive.

<p align="center">
  <img src="assets/en/step-4.png" width="365" alt="Step five of Mac setup with Accessibility and Open Skydive">
  <img src="assets/en/access.png" width="365" alt="Mac settings with separate switches for voice shortcuts and desktop clicks">
</p>

<p align="center"><img src="assets/en/mode.png" width="720" alt="Live Mic is selected. Tap Start mic to begin."></p>

## Zoom and click on the desktop

<p align="center"><img src="assets/en/landscape.png" width="720" alt="Landscape view with Hold to Talk at the bottom center"></p>

Rotate your phone or use the rotation button. In landscape, the toolbars tuck away and **Hold to Talk** stays at the bottom center when audio is available. Tap the picture in viewing mode to show the controls.

<p align="center"><img src="assets/en/controls.png" width="720" alt="Landscape player with the Skydive menu, Control, Fit and Disconnect buttons visible"></p>

- **Zoom in.** Double-tap or pinch. Drag to move around the enlarged picture. Tap **Fit** to see the entire desktop.
- **Virtual mouse.** Grant Accessibility on the Mac and enable **Allow mouse control from paired phones**. Tap **Control** and slide one finger to move the pointer. Tap anywhere to click at the pointer, or hold and slide to drag. Lift to release. Use two fingers to pan or zoom. Tap **Exit Control** to return to viewing.
- **Return to viewing.** Tap **Exit Control**. Each new connection starts in viewing mode.

**Screenshots and recording.** At the bottom of Android Home, select **Screen capture**. Enable the paired home screen, desktop or Mac sign-in window separately. Select **Save**. Enabled pages can also appear during screen sharing.

## Before you leave home

1. Keep the Mac awake and the host running. Turn off Wi-Fi on Android and test **Connect Mac** over cellular.
2. To sign in after the Mac locks, open **Remote Login**, the third tab on the Mac. Select **Open Sharing Settings** on the left. In **General → Sharing**, turn on [Screen Sharing](https://support.apple.com/guide/mac-help/turn-screen-sharing-on-or-off-mh11848/mac). Choose **Only these users** and add your Mac account. Limit access to trusted networks.
3. When the Mac is locked, tap **Connect Mac**, then **Sign In to Mac** on Android. Verify the hostname, sign in with the Mac account that runs Skydive and choose the current desktop. If a lock screen appears, finish signing in there. HD resumes automatically after unlock. You can also tap **Resume HD**.
4. If the Mac asks for another sign-in method, use [another viewer](mac/README.md#use-another-viewer) and return to **Check & Reconnect**.

<p align="center"><img src="assets/en/remote.png" width="410" alt="Remote Login tab on the Mac with Open Sharing Settings and Check Again"></p>

**Stay connected while viewing.** Disconnecting or switching apps may lock the Mac again. End listening before disconnecting. Revoking a phone ends its stream and in-app authorization. Close external viewer sessions separately.

## Reconnect after a drop

<p align="center"><img src="assets/en/offline.png" width="720" alt="Connection lost over the paused desktop, with Reconnect above Return Home"></p>

The first time you connect, the home screen stays visible until the desktop is ready. If a live stream drops, audio stops and the last frame stays on screen under **Connection lost**. Tap the upper mint button, **Reconnect**, to resume manually. Tap the lower button, **Return Home**, to leave.

Switching to another app stops the stream. Returning from a live session prompts a reconnection attempt. Returning from the connection-lost screen takes you home. A Mac lock or revoked pairing clears the picture. Sign in after a lock, or pair again after revocation.

## Troubleshooting

**Help at the point of failure.** Select **View setup guide** on an error to open the matching instructions and screenshot. Close the guide to return to the app. After a network interruption, **Reconnect** remains available on the paused desktop.

<p align="center">
  <img src="assets/en/offline.png" width="48%" alt="Connection lost with View setup guide and Reconnect">
  <img src="assets/en/guide.png" width="48%" alt="The setup guide opens with the connection recovery instructions">
</p>

| What you see | What to try |
| --- | --- |
| No host in the Dock | Click the double chevron in the menu bar or open Skydive Mobile from Applications. |
| Mac busy | Tap **Disconnect** on the other phone, then connect again. |
| No picture or repeated drops | Check the Mac is awake, the host is running and the display is connected. End listening, stop the host and choose **Settings → Video width → 1280** before restarting the host. |
| Tailscale connected, HTTPS name missing | Choose [Direct IP](#away-from-home) or enable MagicDNS and HTTPS Certificates in the active network. |
| Works at home only | Connect Tailscale on both devices. If you paired on the local network, switch the host to **Tailscale** and scan a fresh code. |
| Expired code or changed address | Select **Add Phone** on the Mac. On Android, open **Manage Pairing** and scan the new code. |
| The meter stays at zero | Open the microphone step in the Android **Setup Guide**. Open app settings, select **Permissions → Microphone → Allow only while using the app**, then try again. |
| Skydive Mobile Mic is missing | Confirm you installed the microphone component. Click **Check Again** in step 4 of Mac setup. If needed, stop the host and select **Refresh Audio Service**. Sound will pause briefly. |
| Skydive can't hear you | Check **Phone Mic**, the Mac input, the Skydive input and the listening indicator, in that order. |
| The listening state stays the same | Check that Skydive is running, grant Skydive Mobile Accessibility access and verify both global shortcuts on the Mac. |

## Permission and connection reference

<details>
<summary>Why does the installer ask for an administrator?</summary>

The PKG installs Skydive Mobile in Applications. The optional Skydive Mobile Mic component adds a system audio input for phone audio. For viewing or testing levels only, deselect it under Customize. Open the app after installation. If macOS asks you to verify the developer, compare the SHA-256 checksum before reviewing the installer in Privacy & Security.

</details>

<details>
<summary>Screen Recording · Required for viewing</summary>

Shares the selected display with a paired phone. Open System Settings → Privacy & Security → Screen & System Audio Recording (or Screen Recording) and enable Skydive Mobile. Reopen the app if prompted and select Check Again. Continue when the permission shows a checkmark. Use the double chevron in the menu bar to reopen the panel.

</details>

<details>
<summary>Same Network · Local Network access</summary>

Allows local connections between your phone and Mac. Connect both to the same trusted Wi-Fi and select Same Network. Choose Allow when prompted. To restore access, open Privacy & Security → Local Network on the Mac and enable Skydive Mobile or RelayHost if listed. Guest Wi-Fi may isolate devices. Try a network that permits device-to-device traffic. After changing networks, restart the host and pair again.

</details>

<details>
<summary>Away from home · Why allow a VPN?</summary>

Tailscale uses a VPN configuration to connect your devices across networks. Install Tailscale on both devices, sign in as the same user on the same network and approve its VPN configuration. Confirm both show Connected. If approval is pending, ask the network administrator to approve the device. For local Wi-Fi only, select Same Network.

</details>

<details>
<summary>Tailscale hostname · Enable HTTPS</summary>

Choose Tailscale hostname mode for in-app sign-in to a locked Mac. Open your current network’s DNS console. Enable MagicDNS, then choose HTTPS Certificates → Enable HTTPS. Certificate logs publish device DNS names. Rename sensitive devices first. Start the host. If the name is missing, check the selected network and Serve access or use Direct IP.

</details>

<details>
<summary>Direct IP · Tailscale or Headscale</summary>

Use Direct IP with Headscale or when MagicDNS is off. Use the same account on both devices. Leave the field blank or copy this Mac’s 100.x IPv4 from the Tailscale menu. Start the host and scan again to verify its certificate. For a timeout, unlock the Mac, check both devices are online and ask the administrator to check private access from the phone to TCP port 8443 on the Mac. No router port forwarding is required.

</details>

<details>
<summary>RelayHost.app requests incoming connections</summary>

RelayHost is the connection helper inside Skydive Mobile. For Same Network or Direct IP, choose Allow so your phone can reach it. If you selected Deny, open System Settings → Network → Firewall → Options. Set RelayHost or Skydive Mobile to Allow incoming connections. Keep the firewall on. Restart the host, scan the code and check that the desktop appears.

</details>

<details>
<summary>Host offline, port busy or still waiting</summary>

If the host is offline, select Start Host. For a busy port, stop any duplicate Skydive Mobile host. If another service owns the port, check with its administrator. Waiting for phone means the host is ready. Select Add Phone. If your phone reports Mac busy, disconnect the phone currently watching.

</details>

<details>
<summary>Invalid code or scan failed</summary>

The camera reads the code on your Mac. The photo picker needs just one complete QR image. For paste, use Copy Pairing Link on your Mac. The full link includes a one-time credential. Send it privately to your own phone. A code works once for five minutes. If it expires or your address, certificate or connection method changes, select Add Phone again.

</details>

<details>
<summary>Microphone access and voice modes</summary>

Microphone access enables level testing and speech. Meter sends audio to the Mac for a level check. For conversations, set input to Skydive Mobile Mic and keep your speakers or headphones as output. Release to mute in push-to-talk mode. In live mode, tap to start and tap again to mute. A disconnect or backgrounding stops audio. Start it manually after reconnecting.

</details>

<details>
<summary>Virtual microphone unavailable</summary>

Check that Skydive Mobile Mic was selected in the PKG. Run the installer again and select it under Customize if needed. Use Check Again in step 4 on the Mac. If it is still missing, end listening, stop the host and select Refresh Audio Service. Sound pauses briefly. Check for the new input under Sound.

</details>

<details>
<summary>Voice shortcuts and mouse permissions</summary>

Allows Skydive Mobile to send shortcuts and mouse events to the Mac. Skip this for viewing only. Enable Skydive Mobile in System Settings → Privacy & Security → Accessibility. Select Check Again and enable only the shortcuts or mouse controls you want in host Settings. If nothing happens, unlock the Mac, update both apps and verify the shared display.

</details>

<details>
<summary>Skydive cannot see or hear you</summary>

Sign in to ChatGPT for Mac and open Skydive. Grant ChatGPT screen recording for screen context, microphone for speech and Accessibility for desktop actions as needed. Select Skydive Mobile Mic as its input. Muting the phone and ending listening are separate actions. Check the listening indicator on your Mac when done.

</details>

<details>
<summary>Virtual mouse not responding</summary>

Update both apps and enable Accessibility and mouse control on the Mac. Mute the microphone, select Control, then slide to position the pointer. Press and hold before dragging. Exit Control to double-tap for zoom.

</details>

<details>
<summary>Display unavailable or video decoding failed</summary>

Confirm the selected display is connected and awake. Stop the Mac host, select the display again and set Settings → Video width to 1280. Start the host and select Reconnect on your phone. Increase the width once playback is stable.

</details>

<details>
<summary>Connection fails or the picture disappears</summary>

Keep the Mac awake, the host running and the display connected. Check Wi-Fi or the selected private network on both ends. Pair again after switching modes. Tap Reconnect for a frozen stream. A lock or revoked pairing clears the picture. Unlock or pair again. Start with a lower video width on an unstable connection.

</details>

<details>
<summary>Screen Sharing · Only for locked sign-in</summary>

Screen Sharing lets you sign in remotely using your Mac account. Pair in Tailscale hostname mode. Open System Settings → General → Sharing → Screen Sharing, choose Only these users and add your own Mac account. Keep the Mac awake and restrict access to trusted networks. Test over cellular with Wi-Fi off. For Direct IP or Same Network, unlock on the Mac first.

</details>

<details>
<summary>Mac locks again or asks for another sign-in method</summary>

Check your Mac account’s Screen Sharing access, choose the current desktop and keep the app in the foreground. For viewer loading errors, update Android System WebView or iOS. If the Mac requires another sign-in method, use a trusted external viewer, then select Check & Reconnect. Disconnecting or leaving the app may lock the Mac again.

</details>

[Home](README.md) · [Mac host guide](mac/README.md) · [Downloads and checksums](RELEASE_NOTES.en.md)
