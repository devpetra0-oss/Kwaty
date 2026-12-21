# Task: Live stream screen + Firebase push notifications (Quwwati Flutter app)

## Context
Quwwati (قوتي) is a church app (Flutter, Arabic/RTL). Project root: `quwwati_flutter`.
The section "كنيستنا ← مباشر" already plays the church's current YouTube live (channel: https://www.youtube.com/@MarGergesChurch/streams).

The Laravel backend is being updated to:
- detect when the channel goes live,
- send an FCM push to the topic `live`,
- expose `GET {API_BASE_URL}/live/current`.

Your job: wire the app to that backend and to Firebase Cloud Messaging.

## API contract (fixed, don't change)
`GET {API_BASE_URL}/live/current` → 200:
```json
{ "live": null }
```
or
```json
{ "live": { "videoId": "abc123", "title": "القداس الإلهي", "thumbnail": "https://..." } }
```
FCM message sent to topic `live`:
- notification: title `🔴 بث مباشر الآن`, body = video title
- data: `{ "type": "live", "videoId": "<id>" }`

## Before writing code: explore the project first
- Find the existing "مباشر" screen/widget inside the كنيستنا section and see how it currently gets the video (hard-coded link? channel URL? webview?) and which player package it uses.
- Detect the conventions in use and follow them. Don't add a parallel architecture.
  - state management (Provider / Riverpod / Bloc / GetX / setState)
  - HTTP client (dio / http) and where the API base URL is configured
  - routing (Navigator / go_router / GetX routes)
  - folder structure
  - theme
- Check whether Firebase is already set up:
  - `firebase_options.dart`
  - `android/app/google-services.json`
  - `ios/Runner/GoogleService-Info.plist`
  - `Firebase.initializeApp` in `main.dart`
- If Firebase is **not** configured, don't fake the config files. Stop at that step and tell me to run `flutterfire configure`, then continue with everything else.

## Requirements

### 1) Live screen (modify the existing مباشر screen, don't create a duplicate)
- On open, call `/live/current`.
  - If `live != null`, play `videoId` in the player. Keep the existing player package if it works with live streams; otherwise use `youtube_player_flutter` with `isLive: true` and autoplay.
  - Show the title under the player.
  - If `live == null`, show an empty state: icon, `لا يوجد بث مباشر الآن`, the subtitle `هيوصلك إشعار أول ما البث يبدأ`, and a button `البثوث السابقة` that opens the channel streams URL in the YouTube app or browser (`url_launcher`, external mode).
- Pull-to-refresh, plus loading and error states (error: retry button, Arabic message).
- The screen must also accept an optional `videoId` argument. When it's opened from a notification, play that video immediately without waiting for the API.
- Remove the old hard-coded live link if there is one. The API is now the source of truth.
- RTL and existing app theme/fonts.
- Dispose the player controller properly.

### 2) Push notifications
- Packages: `firebase_core`, `firebase_messaging`. Add `flutter_local_notifications` only if it's needed for foreground display, or if it's already in the project.
- At app start, after `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`:
  - request notification permission (iOS + Android 13+)
  - `subscribeToTopic('live')`
  - Don't block the first frame: run the init after `runApp` or without awaiting the UI on it.
- Tapping the notification must open the مباشر screen with `data.videoId`. Handle all 3 cases:
  - app in background → `FirebaseMessaging.onMessageOpenedApp`
  - app terminated → `getInitialMessage()`; navigate after the first frame
  - app in foreground → `FirebaseMessaging.onMessage`. Android doesn't show the system notification here, so show an in-app banner/SnackBar with a `شاهد` action, or a local notification. Pick whichever fits the project.
- Navigation from outside the widget tree: use the project's router, or a global `navigatorKey` if it uses plain Navigator.
- Only react to messages where `data.type == 'live'`, so other notification types added later aren't broken.
- Register a background handler with `FirebaseMessaging.onBackgroundMessage` (top-level function, `@pragma('vm:entry-point')`). It can be a no-op for now.

### 3) Platform setup
- **Android**:
  - `POST_NOTIFICATIONS` permission (check whether the plugin already merges it)
  - a default notification channel/icon via `<meta-data>` if needed
  - `minSdk` compatible with firebase_messaging
- **iOS**:
  - enable Push Notifications + Background Modes → Remote notifications in `Runner.entitlements` / Info.plist (`UIBackgroundModes` → `remote-notification`)
  - tell me I must upload the APNs key in Firebase Console. I'll do that manually.

### 4) Code quality
- Put the API call in the existing service/repository layer, with a small model `LiveInfo { videoId, title, thumbnail? }` and `fromJson`.
- No API keys in the app. The YouTube key stays on the server only.
- Run `flutter analyze` and fix new warnings.

## Out of scope
- No backend changes.
- Don't redesign other screens.

## When you finish, give me
1. The list of files created or changed.
2. The manual steps left for me:
   - `flutterfire configure` if needed
   - APNs key
   - setting the API base URL
3. How to test:
   - send a test message from Firebase Console → Messaging to topic `live` with custom data `type=live`, `videoId=<any live or video id>`
   - check all 3 states (foreground / background / terminated)
   - check the empty state when `/live/current` returns `null`
