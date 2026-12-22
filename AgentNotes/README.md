# Journal agent notes

Working notes for anyone (human or assistant) changing this app. Written from the source tree as it stands today.

## Existing files

App target sources live under `Journal/`.

```
Journal/
  App/
    ContentView.swift                 root view, splash gate, NavigationSplitView on iPad, sheets for editor, setup and about
    JournalApp.swift                  @main scene
  Capabilities/
    AppCapabilities.swift             list of configured Apple capabilities and identifiers
    CameraAccessService.swift         AVCaptureDevice.requestAccess wrapper
    CloudSyncService.swift            NSUbiquitousKeyValueStore wrapper for the compact text payload
    NotificationPermissionService.swift  UNUserNotificationCenter authorization wrapper
    PermissionAccessService.swift     camera, microphone, speech, calendar and reminders permission state
    PhotoLibraryAccessService.swift   PHPhotoLibrary.requestAuthorization wrapper
    PushNotificationService.swift     authorization plus remote notification registration
  Components/
    DesignTokens.swift                Colour, Font, Metric, PaperCard, SectionCard, StampBadge, MoodChip
    EntryRow.swift                    one row in the timeline list
    Localization.swift                AppLanguage, LanguageManager, JournalLocalization, Bundle install
    NotePaper.swift                   ruled, grid, dotted and plain paper background plus writing field
    PaperFeatureLocalization.swift    strings for Pencil and note paper features
  Models/
    JournalEntry.swift                JournalEntry, Mood, TimelineFilter, DayGroup, JournalPrompt, MediaStore
    JournalSettings.swift             JournalSettings and its enums
  Store/
    JournalStore.swift                @Observable @MainActor store: entries, settings, sync, reminders, calendar export
  Views/
    AboutView.swift                   version, sync status, reminder controls, permission rows
    EntryEditorView.swift             writing, photos, camera, voice memo with transcription, Pencil, calendar and reminder export
    SetupView.swift                   language, journal options, paper style, reminder, calendar access, storage, permissions
    SplashView.swift                  Lottie opening page with the Journal wordmark
    TimelineView.swift                entry list, prompt card, search, filter menu, toolbar
  Journal.entitlements
  Resources/
    Assets.xcassets/
project.yml
README.md
```

## What the app does

Journal is a private diary for iPhone and iPad. The user writes an entry, picks a mood, attaches photos or a drawing, records a voice note with optional speech transcription, and can send the entry to Calendar or Reminders. Nothing leaves the device except the text payload the user syncs through iCloud key-value storage.

## Screens

- `SplashView` covers the app for 2.5 seconds, then fades to the journal.
- `TimelineView` is the home screen. It groups entries by day, shows a daily prompt card, and carries search, a filter menu, the new entry button and the more menu.
- `EntryEditorView` edits one entry as a full-screen sheet. The draft lives in local `@State` and only reaches the store on Save.
- `SetupView` holds language, prompt, entry count, starting timeline, note paper, Pencil, daily reminder, calendar access, storage and permission controls.
- `AboutView` shows the version, sync status, reminder toggle and permission rows.
- On regular width, `ContentView` puts a `JournalSidebar` next to the timeline in a `NavigationSplitView`. On compact width the timeline is a plain `NavigationStack`.

## Data and storage

- `JournalEntry` holds `id`, `title`, `body`, `mood`, `createdAt`, `updatedAt`, `photoFiles`, `voiceFile` and `transcript`.
- `MediaStore` keeps photos and audio inside the app's Documents folder and writes `entries.json` there too.
- `JournalStore` owns every write. It saves locally first, then pushes a text-only payload to `CloudSyncService`. Photos and audio stay on the device that recorded them.
- Settings and the daily reminder flag live in `UserDefaults`; `JournalSettings` also syncs through key-value storage.
- `CloudSyncService.keyValue` and `saveKeyValue` guard on `FileManager.default.ubiquityIdentityToken`, so a signed-out device keeps working locally.

## Permissions and capabilities

- Camera: `AVCaptureDevice.requestAccess(for: .video)` before `UIImagePickerController`. Denied shows an alert with an Open Settings button.
- Photo library: `PhotosPicker`, so no library prompt is needed. `PhotoLibraryAccessService` exists for read-write cases and is not on the default path.
- Microphone and speech: `AVAudioApplication.requestRecordPermission` then `SFSpeechRecognizer.requestAuthorization`. A denied microphone blocks recording with a message; a denied speech permission still records audio but leaves the transcript empty.
- Calendar and reminders: EventKit, with write-only or full calendar access picked by `JournalSettings.calendarAccess`. Denied returns a `ServiceStatus.failure` that the editor shows under the buttons.
- Notifications: authorization is requested when the user turns the daily reminder on. The category `journal.reminder` carries an Open journal action.
- Push notifications: `PushNotificationService.registerForRemoteNotifications()` runs after authorization. The app has no AppDelegate, so device tokens are not consumed anywhere yet.
- iCloud key-value: observed through `NSUbiquitousKeyValueStore.didChangeExternallyNotification`, on foreground, and on `NSUbiquityIdentityDidChange`.

## Localization

`LanguageManager` keeps the selected language in `UserDefaults` and reads the shared value through iCloud key-value storage. `ContentView` applies `locale` and `layoutDirection` from it, so Arabic flips the layout. New user-facing strings belong in the catalog in `Components/Localization.swift`, and Pencil or note paper strings in `Components/PaperFeatureLocalization.swift`.

## Build

```sh
xcodegen generate
xcodebuild -project Journal.xcodeproj -scheme Journal -destination 'generic/platform=iOS Simulator' build
```

Minimum iOS 18.0. Lottie 4.5 or later is the only package, used by `SplashView`.
