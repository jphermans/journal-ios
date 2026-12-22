# Journal

Journal is an iOS app built with SwiftUI.

## App details

| Field | Value |
| --- | --- |
| Bundle identifier | `io.jphsystems.Journal` |
| Minimum iOS | 18.0 |
| Devices | iPhone + iPad |

## Capabilities

Camera, iCloud Key-Value Sync, Notifications, Photo Library, Push Notifications

## Swift Package Manager dependencies

- **Lottie** — product `Lottie` from 4.5.0 (https://github.com/airbnb/lottie-spm.git)

## Build

Open `Journal.xcodeproj` in Xcode, or regenerate it and build from the command line:

```sh
xcodegen generate
xcodebuild -project Journal.xcodeproj -scheme Journal -destination 'generic/platform=iOS Simulator' build
```

Built with [iOS Build Assistant](https://github.com/jphermans/ios-build-assistant).
