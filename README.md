# Swift Reminders (Flutter)

## Setup
```
flutter pub get
dart run build_runner build -d   # generates app_db.g.dart
```

## Android
1. Run `flutter create .` once to generate the android/ folder if missing.
2. Merge `android_manifest_additions.xml` into `android/app/src/main/AndroidManifest.xml`.
3. Add overlay entrypoint in `android/app/src/main/AndroidManifest.xml` activity tag and
   register `lib/overlay_main.dart`'s `overlayMain()` per flutter_overlay_window docs
   (it auto-discovers `@pragma('vm:entry-point')` functions).
4. minSdkVersion 23+ in android/app/build.gradle.
5. Request SYSTEM_ALERT_WINDOW at runtime via `OverlayService.requestPermission()`
   before calling `showBubble()`.
6. Home screen widgets (small/medium/large) need native Kotlin `AppWidgetProvider`
   classes + layout XMLs under android/app/src/main/res — home_widget plugin reads
   the keys written by `HomeWidgetService`. Scaffold this once `flutter create .` has run.

## Run
```
flutter run
```

## Architecture
- State: Riverpod
- DB: Drift (SQLite) — offline-first, reactive streams
- Notifications: flutter_local_notifications, full-screen + action buttons, persistent ongoing
- Floating bubble: flutter_overlay_window (separate isolate entrypoint in overlay_main.dart)
- Widgets: home_widget plugin, data synced from HomeWidgetService.updateNext()
- Repeat alarms: android_alarm_manager_plus for exact rescheduling on repeat reminders
- Voice assistant: speech_to_text + flutter_tts (lib/services/voice_assistant_service.dart),
  surfaced as a tab in the bottom nav (lib/screens/voice_assistant_screen.dart).
- Read-notes-aloud: flutter_tts, a separate "Listen" page reachable from the
  headphones icon on the Notes tab (lib/screens/notes_listen_screen.dart).

## Voice assistant
Tap the **Assistant** tab and tap the mic to start it. While it's on it keeps
re-listening after every pause, so you can give it several commands in a row
without tapping again:
- "Remind me to call mom in 20 minutes"
- "What's next?"
- "Mark it done"
- "Read my notes"
- "Stop listening"

Notes on "background":
- Because the assistant lives in a service singleton (not inside a single
  screen), it keeps listening as you switch tabs within the app — it doesn't
  get torn down when you leave the Assistant tab.
- True OS-level background listening while the app is fully closed/killed
  (like a real always-on wake-word assistant) needs a native Android
  foreground service + wake-word engine, which is outside what
  speech_to_text/flutter_tts alone provide. The Android manifest additions
  already include `FOREGROUND_SERVICE` and `RECORD_AUDIO`, so a native
  foreground service can be added on top of this later if you want true
  closed-app background listening.
- iOS additionally needs `NSMicrophoneUsageDescription` and
  `NSSpeechRecognitionUsageDescription` entries in Info.plist before
  `speech_to_text` will request mic access.

## Reading notes aloud
Open **Notes → headphones icon (top right)** to get a dedicated page that
reads each note aloud via text-to-speech, with per-note play/pause controls.

## Not yet wired (stubs/TODO)
- Voice notes (record + playback)
- Rich text checklist note type UI (model field `type` exists)
- Backup & Restore (export/import sqlite file)
- Calendar view
- Search everything
- Native widget layouts (Kotlin side)
- A real native foreground service for fully-closed-app voice listening
- Wake-word detection (current assistant requires tapping the mic once)
