# RmtCameraY · iOS remote

![iOS build](https://github.com/lzzyha/RmtCameraY/actions/workflows/ios.yml/badge.svg)

The iPhone remote for [RmtCameraX](https://github.com/lzzyha/RmtCameraX) (Android camera node): discover and pair a camera, preview live, shoot, record, browse the album and save to Photos.

> 中文：[README.md](README.md) · Requirements and design: [REQUIREMENTS](https://github.com/lzzyha/RmtCameraX/blob/main/docs/REQUIREMENTS.en.md) / [DESIGN](https://github.com/lzzyha/RmtCameraX/blob/main/docs/DESIGN.en.md)

## Features

- **Discovery**: Bonjour (`_rcam._tcp`), manual IP, or scanning the QR code on the camera screen; when the code carries hotspot credentials the app tries `NEHotspotConfiguration` to join automatically.
- **Pairing**: a 6-digit PIN is exchanged for a token stored in the Keychain; the last camera is reconnected on launch.
- **Preview**: a hand-written MJPEG parser for `multipart/x-mixed-replace`, decoded frame by frame, with a visible notice when the stream stops.
- **Control**: shutter, record start/stop, recording timer, battery/free-space/frame-rate status bar.
- **Album**: thumbnail grid, paging, pull to refresh, long-press delete; detail view supports viewing, local video playback, saving to Photos and sharing.
- **Settings**: photo quality, video resolution, preview frame rate, audio recording, device information.

## Requirements

- macOS with Xcode 15+ (SwiftUI, iOS 16+)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- An Apple signing identity (a free personal account works, 7-day builds)

## Generate and run

The repository does not carry an `.xcodeproj` (to avoid binary churn); generate it:

```bash
cd RmtCameraY
xcodegen generate
open RmtCameraY.xcodeproj
```

Then in Xcode:

1. Select the `RmtCameraY` target → Signing & Capabilities, pick your Team and a unique Bundle Identifier (default `com.lzzyha.rmtcameray`).
2. Make sure **Hotspot Configuration** is present (`RmtCameraY.entitlements` declares it; free accounts may not enable it — the app then falls back to asking you to join the Wi-Fi manually, with no loss of functionality).
3. Run on a device (the simulator can neither scan nor join the camera hotspot).

## Using it

1. Connect the iPhone to the camera hotspot (or the same Wi-Fi).
2. Open the app → scan from the top right; or pick a camera under "nearby cameras" and enter the 6-digit PIN.
3. Three tabs after connecting: viewfinder / album / settings.
4. In the album, any item can be saved to Photos; videos are cached locally before playback.

## Layout

```
RmtCameraY/
├── App/           # entry point and tabs
├── Net/           # protocol models, HTTP client, MJPEG parser, Bonjour, hotspot join
├── Store/         # session state, Keychain/device persistence, downloader, Photos writer
└── Views/         # connect, viewfinder, album, detail, settings, scanner
docs/PROTOCOL.md   # protocol shared with the camera
```

## About verification

The project was written on Windows and compiled for real on a macOS runner in GitHub Actions (`macos-15`, Xcode 16.4):

- `xcodegen generate` + `xcodebuild -destination 'generic/platform=iOS Simulator'`: **BUILD SUCCEEDED, 0 errors**, with only a harmless `appintentsmetadataprocessor` notice.
- Status is shown by the badge above; the workflow lives in `.github/workflows/ios.yml`.
- The protocol follows `docs/PROTOCOL.md`; the same endpoints are covered by JVM unit tests (real sockets) on the camera side.

**Not done yet**: running it on a device or simulator. CI only builds the unsigned simulator target, so scanning, hotspot joining and preview still need a real device, and signing/team must be configured once in Xcode.

## Known limits

- iOS cannot create a hotspot; the app joins the camera's, or both share a router.
- The Hotspot Configuration capability needs a provisioning profile; otherwise auto-join fails and the app asks you to connect manually.
- Plain HTTP: `Info.plist` enables `NSAllowsArbitraryLoads` so LAN IPs work. Before shipping, narrow this to `NSAllowsLocalNetworking` or move to HTTPS.
- Video playback requires downloading the file to a temporary directory first (no progressive streaming).
- No background survival: preview stops when the app is backgrounded (an iOS restriction).

## Roadmap

- [ ] Android remote (reuse `docs/PROTOCOL.md`, Compose UI)
- [ ] Progressive playback / remote streaming
- [ ] Gesture zoom, focus, exposure
- [ ] Multi-camera switching and preview quality tiers
- [ ] Automatic reconnect and a retry queue for failed requests

## License

MIT, see [LICENSE](LICENSE).
