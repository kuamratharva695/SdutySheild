# Study Lock - Flutter Android App (Frontend)

App name: **Study Lock**. Android applicationId stays `com.studyshield.app` (changing it needs moving the Kotlin files).

## Screen flow (order is fixed)
01 Splash -> 02 Focus on Your Studies -> 03 Login (Google / Email) -> 04 Radar -> quiz (05..10 + fixed 20..25: how did you hear, exam,
distraction, screen time, phone problems, remember, study goal, schedule, study time) -> permissions (usage, accessibility,
display over other apps + popup guide, background) -> Gift Box (tap to claim) -> PRO Rs.1 -> Home timer (16/18) -> Achievement (17) / Setting (19).
Milestone card (13) opens after a study session completes. "<App> is blocked during focus" (15) is the native overlay.

## Setup
1. Flutter stable (3.24+), Android SDK, a REAL Android phone (Accessibility / Usage features do not work on emulators).
2. `flutter pub get` then `flutter run`. Mock mode is ON (`USE_MOCK_API = true`), everything works offline with local mock data.
3. Optional: put `rain.mp3, forest.mp3, lofi.mp3, whitenoise.mp3` into `assets/audio/` (Sound toggle plays lofi during focus).
4. The font (Plus Jakarta Sans) is downloaded by `google_fonts` on first run; bundle the font files for fully offline use.

## Real backend
1. `lib/core/config/app_config.dart` -> `USE_MOCK_API = false`
2. `.env` -> `API_BASE_URL=http://<PC-LAN-IP>:3000/api` (emulator `http://10.0.2.2:3000/api`, release must be https), `GOOGLE_WEB_CLIENT_ID=<Web OAuth client id>`
3. Run the backend ZIP (`npm run dev`). Release builds block plain http.

## Keys / consoles
- PayU Key + Salt: ONLY in the backend `.env` (hash is created on the server).
- Google Sign-In: Web client id in `.env` + backend `GOOGLE_CLIENT_ID`; Android OAuth client with your SHA-1.
- Firebase push (optional): put `android/app/google-services.json`; the plugin is applied only if the file exists.
- Instagram Story share: create an app at developers.facebook.com, copy its App ID into `.env` as `FACEBOOK_APP_ID`. Without it (or without Instagram installed) the app falls back to the normal share sheet.
- Google Play Billing product: `studylock_pro_1month` (one-time product, bought as a consumable so it can be bought again after the month ends; no auto-renew).
- Paywall review text lives in `kTestimonials` (app_config.dart): replace with real reviews before release.

## Build
`flutter build apk --release` (signed with the debug key; add your own keystore before Play Store).

## Native (Kotlin) parts
Accessibility service (blocks apps / Shorts / websites / Settings during Strict Lock, shows the Study Lock overlay with "Stay in Focus"),
Notification listener, Device Admin (uninstall protection), Boot receiver, Foreground service.
Blocked events are queued on the phone and uploaded to `POST /blocked-log` when the app opens.

## Notes
- Strict Lock: gold lock icon only. While a strict timer runs, Stop/Pause, Logout, Delete account and Strict/Uninstall toggles are locked; only Emergency Unlock (60 s) works.
- Free-plan limits are not enforced (Rs.1 PRO only); backend has `ENFORCE_FREE_LIMITS` if you want them.
- Extra screens beyond the 29 designs: Email login form, Accessibility permission step (same template), Block Apps / Internet Protection / Study Schedule lists, a "Skip" link on permission steps, Sound row + Log out / Delete account in Settings.
"# SdutySheild" 
