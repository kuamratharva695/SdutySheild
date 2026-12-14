# Study Shield - Flutter Android App (Frontend)

App name: **Study Shield**. Android applicationId stays `com.studyshield.app` (changing it needs moving the Kotlin files).

## Screen flow
Splash -> Radar (animated, real app icons) -> "Welcome to Study Shield!" bottom sheet (Google / Skip & continue / email) -> "Checking for previous data..." -> Coach ->
9 quiz questions -> 3 animated intro slides (Shorts & Reels, Notifications, Home-screen widget) -> permissions (usage, accessibility, display over other apps + popup guide,
background; each opens an explanation sheet and the app auto-detects the grant and moves on) -> Gift Box -> PRO Rs.1 -> Home.
Only 3 tabs: **Home** (timer), **Achievement** (profile, PRO card, streak, milestones), **Setting** (App Limits, Block Shorts, Websites, Apps to Block,
Strict mode protections, Schedule, toggles, account).
Milestone card opens after a completed session. "<App> is blocked during focus" is the native overlay.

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
Accessibility service (blocks apps / Shorts / websites / Settings during Strict Lock, shows the Study Shield overlay with "Stay in Focus"),
Notification listener, Device Admin (uninstall protection), Boot receiver, Foreground service.
Blocked events are queued on the phone and uploaded to `POST /blocked-log` when the app opens.

## Voice
Bubbles type word by word and are read aloud (Android text-to-speech, en-IN). Use the speaker icon to mute.

## Notes
- Strict Lock: gold lock icon only. While a strict timer runs, Stop/Pause, Logout, Delete account and Strict/Uninstall toggles are locked; only Emergency Unlock (60 s) works.
- Free-plan limits are not enforced (Rs.1 PRO only); backend has `ENFORCE_FREE_LIMITS` if you want them.
- Android blocks Accessibility/Notification access for apps installed from a file ("restricted settings"). The permission screen has a "Setting greyed out?" helper; installing from Play Store / Internal testing avoids it.
- Extra screens beyond the 29 designs: Email login form, Accessibility permission step (same template), Block Apps / Internet Protection / Study Schedule lists, a "Skip" link on permission steps, Sound row + Log out / Delete account in Settings.
