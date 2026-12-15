# DiveRelay

Watch your Mac live and hold to talk to [Skydive](https://learn.chatgpt.com/docs/features/skydive) from an Android phone. Independent project, unaffiliated with OpenAI.

**Early prototype.** This first snapshot contains the macOS capture and transport host. Native Android client in progress. Hardware H.264 capture and local loopback decoding work on an M4 Mac. Phone latency and the full Skydive microphone route still need real-device validation.

## Mac host

Use a recent Mac with Screen Recording permission, Xcode command line tools and [uv](https://docs.astral.sh/uv/).

```sh
./run.sh --list
./run.sh --tailnet --audio meter
```

For private remote use, sign into the same Tailscale account on both devices, with Tailscale HTTPS enabled. This starts a temporary Tailscale Serve session on a free port (default 8443). Keep the QR code private. The pairing credential expires after five minutes and is consumed once. Ctrl+C stops the host.

- Video uses ScreenCaptureKit, VideoToolbox hardware H.264, optional source cropping and a bounded in-flight window.
- Microphone packets contain 10 ms of mono PCM at 48 kHz. The default meter mode only measures audio levels. No speaker playback.
- For the experimental voice path, install [BlackHole 2ch](https://github.com/ExistentialAudio/BlackHole) separately. Select it as the Mac input, keep normal speakers as output and use `--audio blackhole`. Start Skydive and its voice mode manually. Test in a disposable document first.
- Muting the phone does not stop Skydive. End listening and cancel actions on the Mac separately. Screen content is sensitive. Only pair with your own devices.

The host does not record the stream to disk. No public proxy, no embedded OpenAI credentials and no remote keyboard or shell commands.
