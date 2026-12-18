# App update (Flutter)

Sirf ye files badli hain (koi nayi file nahi, pubspec/assets me koi change nahi). Apne project me same jagah par replace karo.
Pehle backend update deploy karo, phir app build karo.

## Kya badla
1. Paywall: dusri image jaisa design (anik78753@gmail.com review, chhota Rs.1), "Redeem code" button "Ask Parent to Pay" ke neeche.
2. Gift box: chhota box, 4 step flow (gift wait -> box hilta hai + dhakkan khulta hai -> Rs.1 card nikalta hai -> PRO paywall).
3. "Add to Home screen" ab alag screen hai (/widget) jo permission (restricted settings) se PEHLE aati hai. Add dabane par restricted settings screen ab nahi hatti.
4. "Upgrade to Pro" card Achievement se hata kar Settings screen me (profile card ke neeche) rakha.
5. PRO lene / redeem karne ke baad Gmail ke bagal me golden glowing diamond (Achievement header aur Settings profile card dono me).
6. Suspended user: login ya app kholne par "Your ID is suspended" screen.

Offline mock mode (bina API_BASE_URL) me test ke liye redeem code: STUDY30
Flutter yahan compile nahi kiya gaya: flutter pub get, flutter analyze, phir build. Koi error aaye to text bhej do.

## Permission fix (nayi)
- Pehli permission screen: "Open App Info" + Allow button. Allow dabane par App info khulta hai.
- Ye screen ab tabhi aage jati hai jab Android khud bataye ki "Allow restricted settings" ho gaya (MainActivity.kt me naya check). Skip / "already allowed" button hata diya, purana saved "done" bhi hata diya.
- Allow karke app me wapas aate hi agli permission screen apne aap aa jati hai.
- Android 13 se pehle wale phone me kuch restricted nahi hota, wahan ye step turant aage badh jayega.
- Files: lib/features/perm_screens.dart, android/app/src/main/kotlin/com/studyshield/app/MainActivity.kt

## Transparent logo (backgroundlogo.png)
- lib/core/ui.dart: app ke andar jahan mascot/logo dikhta hai (splash, radar, login, permission screens, settings, achievements...) ab assets/images/backgroundlogo.png use hota hai.
- pubspec.yaml: backgroundlogo.png assets me add, launcher icon ka adaptive foreground bhi usi se.
- NATIVE screens (blocked screen, strict screen, home-screen widget, Android splash) ye file nahi, android/app/src/main/res/drawable/logo.png use karte hain.
  Un sab me bhi transparent logo ke liye: backgroundlogo.png ko copy karke android/app/src/main/res/drawable/logo.png ki jagah rakh do (same naam logo.png).
- Launcher icon badalne ke liye: flutter pub run flutter_launcher_icons

## Permissions save (nayi)
- Har permission allow hote hi list server me us user ke naam save hoti hai. Same Gmail se login par Auto-start step apne aap done ho jata hai; baaki permissions Android se live check hoti hain, jo pehle se allowed hain wo screen skip ho jati hai.
- Files: perm_screens.dart, repository.dart, endpoints.dart, mock_api_service.dart
