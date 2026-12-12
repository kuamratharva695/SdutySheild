# Study Lock 1.0.1+2: changes on top of the version you sent

Permissions
- Auto-advance rebuilt: checks every 0.7s, on app resume, and (Android side) brings the app back to the front once granted.
  Navigation only runs while the app is visible. A "Continue ->" button appears as soon as a permission shows Allowed.
- Allow sheet: title and points are typed word by word and read aloud.
- New guided fix screen for "App was denied access / Restricted setting" (typed + spoken, 4 steps, auto-continues when
  Accessibility turns on). Opens from "Setting greyed out?" / "Show me the fix".
- Strict Lock needs BOTH Accessibility and Device Admin. The toggle and Start Study check this and open the missing one.

Look
- Near-black background, soft green only as accent, thin ring, no green card borders, neutral nav bar.
- Achievements cards grow with their text (no more 3px overflow / clipped "Locked").

Logos
- See LOGOS_NEEDED.md. Your PNGs in assets/images are used on Quiz, Radar and the Google button;
  block-app lists use the phone's real icons.

Install
- Wrong BIND_* uses-permission lines removed. Release signing via android/key.properties:
  keytool -genkey -v -keystore ~/studylock.jks -keyalg RSA -keysize 2048 -validity 10000 -alias studylock
  android/key.properties -> storePassword, keyPassword, keyAlias=studylock, storeFile=/full/path/studylock.jks
- Uninstall the old build first (different signing key), then install.

NOT compiled here. Run flutter pub get and flutter analyze; send me any error text.
