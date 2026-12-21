# Task: YouTube live detection + Firebase push notifications (Laravel backend of the Quwwati app)

## Context
Quwwati (قوتي) is a church mobile app (Flutter) with a Laravel + MySQL backend (this project).
The app has a section "كنيستنا ← مباشر" that plays the church's current YouTube live stream.
Church channel: https://www.youtube.com/@MarGergesChurch/streams

I want the backend to:
1. Detect automatically when the channel starts a live stream.
2. Send ONE push notification (Firebase Cloud Messaging) to all app users when a live starts.
3. Expose an API endpoint that tells the app whether there is a live right now and which video it is.

The mobile app is being built in parallel against the API contract below. **Do not change the contract** without telling me.

## Before writing code: explore the project first
- Check the Laravel version (`composer.json`) because the scheduler setup is different in Laravel 10 and in 11/12.
- Look at how the existing API is organized: `routes/api.php`, route prefixes/versioning, controllers folder, response format (is there a standard JSON wrapper / API Resource / base controller?). Follow the existing conventions instead of inventing new ones.
- Check whether Firebase / FCM is already used anywhere (e.g. `kreait/laravel-firebase` installed, existing notification service, device tokens table). If something exists, reuse it.
- Check the cache driver in `.env` / `config/cache.php`.
- Database rule: the DB is shared with existing data. If you need a table, use a clear prefix (e.g. `yt_`) and a migration. Prefer the Cache for this feature and avoid new tables unless really needed.

## Requirements

### 1) Config
- Add to `config/services.php`:
  `'youtube' => ['key' => env('YOUTUBE_API_KEY'), 'channel_id' => env('YOUTUBE_CHANNEL_ID')]`
- Add `YOUTUBE_API_KEY`, `YOUTUBE_CHANNEL_ID` and `FIREBASE_CREDENTIALS` to `.env.example` (placeholders only, no real values).
- The channel ID starts with `UC...` (I'll fill it in myself).

### 2) Artisan command `youtube:check-live`
Detection logic (keep it cheap on YouTube API quota: 10,000 units/day):
1. GET the free RSS feed `https://www.youtube.com/feeds/videos.xml?channel_id={CHANNEL_ID}` (no quota). Extract the latest 5 `<yt:videoId>` values.
2. Call `GET https://www.googleapis.com/youtube/v3/videos?part=snippet&id={ids comma separated}&key={KEY}` (costs 1 unit). A video is live if `snippet.liveBroadcastContent == "live"`.
3. **Do NOT use `search.list?eventType=live`**, because it costs 100 units per call.
4. If a live is found, save the current live to the cache key `youtube_live`:
   `{ "videoId": "...", "title": "...", "thumbnail": "<snippet.thumbnails.high.url or null>" }`
   If there is no live, set `youtube_live` to `null`.
5. If any HTTP request fails (RSS or API), log a warning and **don't overwrite the saved state** (so a network blip doesn't make the app say "no live").
6. Send exactly one notification per live video. Use an atomic check such as `Cache::add("yt_live_notified_{videoId}", true, now()->addDays(3))`, and send only when it returns true. Re-running the command during the same live must never send a second notification.
7. Use timeouts on HTTP calls (~15s).

### 3) Push notification (FCM HTTP v1 via Firebase Admin)
- Use `kreait/laravel-firebase` (install it if it's not there). Credentials come from the service-account JSON at `FIREBASE_CREDENTIALS`. That file must not be committed: add it to `.gitignore`.
- Send to the **topic `live`**. The app subscribes all devices to it, so we don't need device tokens for this feature.
- Payload (**this is the contract with the app, keep exact keys**):
  - notification.title: `🔴 بث مباشر الآن`
  - notification.body: the video title
  - data: `{ "type": "live", "videoId": "<id>" }` (all values strings)
  - android.priority: `high`; apns: default sound
- Build the message with `CloudMessage::fromArray([...])` so it works across kreait versions.
- Wrap the send in try/catch and log errors. If sending fails, delete the dedup key so the next run retries.

### 4) Scheduling
- Run `youtube:check-live` every minute with `withoutOverlapping()`.
  - Laravel 11/12: `routes/console.php` → `Schedule::command(...)`
  - Laravel 10: `app/Console/Kernel.php`
- Remind me that the server needs the cron line: `* * * * * cd /path && php artisan schedule:run >> /dev/null 2>&1`

### 5) API endpoint (public, no auth)
`GET /api/live/current` (or follow the existing prefix/versioning, and tell me the final URL).
Response, 200 OK:
```json
{ "live": null }
```
or
```json
{ "live": { "videoId": "abc123", "title": "القداس الإلهي", "thumbnail": "https://..." } }
```
- If the project wraps all responses in a standard format, tell me before you change this shape, because the app expects `live` at the top level.
- Add a short cache-control header (e.g. `max-age=30`). It's optional.

## Out of scope
- No admin panel and no device-token storage.
- Don't touch unrelated code.

## When you finish, give me
1. The list of files created or changed.
2. The exact final endpoint URL.
3. The manual steps left for me (env values, service-account file location, cron, `composer install` on the server).
4. How to test:
   - run `php artisan youtube:check-live` during a real live
   - `curl` the endpoint
   - run the command twice to confirm only one notification is sent
