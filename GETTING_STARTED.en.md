# From installation to your first conversation

**English** · [简体中文](GETTING_STARTED.md) · [Home](README.md) · [Mac host guide](mac/README.md) · [Release notes](RELEASE_NOTES.en.md)

Finish steps 1–3 to see your Mac on Android. Continue through steps 4–5 to talk to Skydive. For access over cellular, choose [Tailscale](#away-from-home) before you pair.

**Language.** The apps follow the system language by default. On the Mac, select the globe at the top of the panel. On Android, select Language at the bottom of the home screen. Choose English, Simplified Chinese or System Default on each device.

<p align="center"><img src="assets/en/tutorial.png" height="385" alt="Android Setup Guide in English"></p>

## 1. Install both apps and share your screen

| Platform | What to do |
| --- | --- |
| [Mac installer · PKG](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Mac-arm64.pkg) | On an Apple silicon Mac running macOS 14 or later, open the package. Keep **Skydive Mobile Mic** selected for voice. To view the desktop or test audio only, choose **Customize** and deselect the microphone. |
| [Android app · APK](https://github.com/kisara115522/Skydive-Mobile/releases/download/v0.4.3/Skydive-Mobile-0.4.3-Android.apk) | On Android 10 or later, open the APK and tap **Install**. If prompted, enable **Allow from this source** for the browser or file manager you used, then return to the installer. You can turn it off again afterward. [Android installation help](https://support.google.com/android/answer/9457058?hl=en) |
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

To use your phone over cellular or a different Wi-Fi network, choose **Tailscale** when you first pair.

1. [Install Tailscale](https://tailscale.com/download) on both devices, sign in with the same account and connect. Approve the VPN configuration when your device asks.
2. In the [Tailscale DNS console](https://login.tailscale.com/admin/dns), enable **MagicDNS**. Under **HTTPS Certificates**, select **Enable HTTPS**. [Tailscale HTTPS setup](https://tailscale.com/docs/how-to/set-up-https-certificates)
3. Check that the Mac has the [Tailscale command-line tool](https://tailscale.com/docs/reference/tailscale-cli). Choose **Tailscale** in Skydive Mobile. The host reads its current HTTPS hostname from Tailscale when it starts.

**Connected, but the host still asks for HTTPS?** Skydive Mobile uses [Tailscale Serve](https://tailscale.com/docs/reference/tailscale-cli/serve) and needs an HTTPS name for this Mac. On a Tailscale-managed network, check [MagicDNS and HTTPS Certificates](https://tailscale.com/docs/how-to/set-up-https-certificates) for the active account. When a certificate is issued, the device’s DNS name appears in a public certificate log. Rename the device first if its name is sensitive.

If you use a self-hosted network, check whether it supports Serve. [Headscale](https://headscale.net/stable/about/features/) supports MagicDNS but lacks Serve. On the same Wi-Fi, choose **Same Network → Start Host → Add Phone**. For remote access, connect both devices to a network with Serve and HTTPS, then pair again.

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

1. Hold your phone upright. Tap **Test Mic** at the bottom right and grant microphone access. Hold the button again and speak. The level should rise as you talk.
2. On the Mac, step 4 of the setup guide lets you stop the host and restart it with the phone microphone. On the **Host** tab, select **Stop Host**, choose **Phone Mic** in the middle of the audio row, then select **Start Host**.
3. Click **Use Phone as Mac Input** below the audio choices. Open **System Settings → Sound**. Set **Input** to **Skydive Mobile Mic** and keep your usual speakers or headphones for **Output**.
4. On Android, tap **Reconnect** if the player is paused or **Connect Mac** from home. The talk button now reads **Hold to Talk**.

<p align="center"><img src="assets/en/mic.png" width="410" alt="Phone Mic selected on the Mac with the input switch directly underneath"></p>

### 5. Start a conversation

1. Sign in to [ChatGPT for Mac](https://chatgpt.com/download/) and open [Skydive](https://learn.chatgpt.com/docs/features/skydive) next to your profile. When prompted, allow ChatGPT to see the screen, control the Mac and use the microphone. Confirm that Skydive uses **Skydive Mobile Mic**.
2. In step 5 of the Skydive Mobile setup guide, click **Accessibility** on the left. Under **System Settings → Privacy & Security → Accessibility**, enable **Skydive Mobile**. Back in the guide, turn on **Allow paired phones to send Skydive shortcuts**. The same option is the third switch in the **Settings** tab.
3. Check your Mac shortcut assignments. **Start Listening** sends Option + Space once. **End Listening** sends Shift + Command + Period once.
4. On Android, tap the picture. Open **Skydive** at the upper left and choose **Start Listening**, the second item. When the Mac panel shows that Skydive is listening, hold the talk button and try asking, “What's on my screen?”
5. Release to mute the phone. Select **End Listening**, the third menu item. **Confirm that listening has ended before stopping the host or restoring the previous Mac input.** To cancel an action already in progress, use **Stop** in Skydive.

<p align="center">
  <img src="assets/en/step-4.png" width="365" alt="Step five of Mac setup with Accessibility and Open Skydive">
  <img src="assets/en/access.png" width="365" alt="Mac settings with separate switches for voice shortcuts and desktop clicks">
</p>

## Zoom and click on the desktop

<p align="center"><img src="assets/en/landscape.png" width="720" alt="Landscape view with Hold to Talk at the bottom center"></p>

Rotate your phone or use the rotation button. In landscape, the toolbars tuck away and **Hold to Talk** stays at the bottom center when audio is available. Tap the picture in viewing mode to show the controls.

<p align="center"><img src="assets/en/controls.png" width="720" alt="Landscape player with the Skydive menu, Control, Fit and Disconnect buttons visible"></p>

- **Zoom in.** Double-tap or pinch. Drag to move around the enlarged picture. Tap **Fit** to see the entire desktop.
- **Click on the Mac.** In the Mac **Settings** tab, enable **Allow clicks from paired phones**, the fourth switch. Grant Accessibility access. On Android, tap **Control** near the lower left, wait for the picture to settle and tap a target to send a single left click.
- **Return to viewing.** Tap **Exit Control**. Each new connection starts in viewing mode.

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

| What you see | What to try |
| --- | --- |
| No host in the Dock | Click the double chevron in the menu bar or open Skydive Mobile from Applications. |
| Mac busy | Tap **Disconnect** on the other phone, then connect again. |
| No picture or repeated drops | Check the Mac is awake, the host is running and the display is connected. End listening, stop the host and choose **Settings → Video width → 1280** before restarting the host. |
| Connect Tailscale and enable HTTPS | Check that Tailscale is connected on the Mac. If connected, [check HTTPS and Serve support](#away-from-home), then start the host again. |
| Works at home only | Connect Tailscale on both devices. If you paired on the local network, switch the host to **Tailscale** and scan a fresh code. |
| Expired code or changed address | Select **Add Phone** on the Mac. On Android, open **Manage Pairing** and scan the new code. |
| The meter stays at zero | Open the microphone step in the Android **Setup Guide**. Open app settings, select **Permissions → Microphone → Allow only while using the app**, then try again. |
| Skydive Mobile Mic is missing | Confirm you installed the microphone component. Click **Check Again** in step 4 of Mac setup. If needed, stop the host and select **Refresh Audio Service**. Sound will pause briefly. |
| Skydive can't hear you | Check **Phone Mic**, the Mac input, the Skydive input and the listening indicator, in that order. |
| The listening state stays the same | Check that Skydive is running, grant Skydive Mobile Accessibility access and verify both global shortcuts on the Mac. |

[Home](README.md) · [Mac host guide](mac/README.md) · [Downloads and checksums](RELEASE_NOTES.en.md)
