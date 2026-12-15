# Skydive Mobile installation guide for agents

Install and verify Skydive Mobile on the user’s Mac and Android phone. Perform the steps you can complete directly. When user input is required, identify the device, the control and the expected result. Continue after the user responds. Communicate in English throughout.

## 1. Check the devices

Confirm an Apple silicon Mac running macOS 14 or later and a phone running Android 10 or later. Check available storage, installed versions and active sharing sessions. If the phone is disconnected, ask the user to connect it as described in step 4 and continue preparing the Mac while they do so.

Upgrade in place and preserve settings and pairing. Ask before interrupting a session, uninstalling an app or clearing data. Leave passwords and system approvals to the user on their device. Keep passwords, pairing codes, private links and device identifiers out of chat and logs.

## 2. Download and verify the installers

Open the [latest stable release in the Skydive Mobile repository](https://github.com/kisara115522/Skydive-Mobile/releases/latest). Record the version and download the Mac arm64 PKG and Android APK from that same release.

Verify each file against the SHA-256 checksums published in the release notes. Check the installer source and APK signature. Stop and report any mismatch. If the operating system displays a security warning, explain it and let the user decide how to proceed.

## 3. Install the Mac host

Run the verified PKG with Skydive Mobile Mic selected by default. Open Skydive Mobile from Applications. Check the host version, the double chevron in the menu bar and the virtual microphone status. If macOS requests a quit and reopen, reopen the app and continue.

## 4. Connect the Android phone

Check for ADB. Install Android SDK Platform-Tools if needed, then run `adb devices -l`.

- If the phone is missing or offline, ask the user to connect it with a USB data cable, unlock it and enable USB debugging if necessary.
- If it is unauthorized, ask the user to verify this Mac and approve the USB debugging request on the phone.
- Wait for the connection and check again. Exclude emulators. Ask the user to choose the target if multiple physical phones are present.

## 5. Install and verify the Android app

Set the variables to the confirmed device and verified APK path, then install in place.

```sh
adb -s "$DEVICE" install -r "$APK"
```

Verify the package name `io.github.kisara115522.diverelay`, confirm the version and launch the app. If signatures conflict, preserve the installed app and explain the options and pairing implications. If the user prefers manual installation, transfer the verified APK, guide them through installation and check the result.

## 6. Check permissions and configuration

Mark each item as ready, awaiting user approval, unverified or optional. Preserve existing network and audio settings.

- **Desktop viewing** — Check Screen Recording on the Mac and local network access for Same Network mode.
- **Voice and control** — Check microphone access on Android, Accessibility on the Mac, Skydive Mobile Mic and audio routing. Keep the usual speakers or headphones as output.
- **Remote access** — Check both devices are on the same private network with the same user. Direct IP supports Tailscale and Headscale without MagicDNS. For locked sign-in choose Tailscale hostname mode, check MagicDNS and HTTPS, then Screen Sharing restricted to the user’s own account. Explain the RelayHost firewall prompt and leave the approval to the user.

## 7. Hand over to the user

Report both installed versions, completed checks and remaining steps. Finish by explicitly asking the user to open the Mac Setup Guide and Android Setup Guide and grant the required permissions personally. Guide them through Meter → Start Host → Add Phone on the Mac, then Scan QR Code on Android. Ask them to confirm the Mac address, verify live video and hold Test Mic to check the audio level.

[Illustrated installation and permissions guide](https://github.com/kisara115522/Skydive-Mobile/blob/main/GETTING_STARTED.en.md)
