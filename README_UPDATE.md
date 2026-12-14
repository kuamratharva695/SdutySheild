# Study Shield 1.0.2+3

Timer
- Custom time = hours + minutes + seconds, minimum 10 seconds, maximum 12 hours (Home and onboarding "Custom Time").
- Green ring removed. Two styles: Digital timer and Flip clock. Chosen in a new onboarding screen ("Which timer do you like?"),
  switchable from the icon on Home and in Settings -> Timer style.
- Sessions under 1 minute are stored but do not count for streak, milestones or Focus Score (backend).

Strict mode
- Only appears/works while a timer is running (Home shows the Strict card; Settings toggle says "Start the timer first").
- Turns off by itself when the timer ends or stops. After that, uninstall works normally, Accessibility stays as it is.
- While timer + Strict are on and someone tries to uninstall or open Settings: our own screen (logo, name, message). Its button goes to the
  home screen and never opens Study Shield.
- Device Admin is no longer used or asked for.
- Android cannot make an app 100% uninstall-proof (Safe Mode / computer). Do not promise that anywhere.

Floating timer
- While a timer runs and another (not blocked) app is open, a small green pill with the live time floats on top. Drag it, tap it to open Study Shield.

Widget
- "Add widget" now really pins the Study Shield widget (logo, today vs goal, progress). Updates from Home.

Logos / layout
- Notification slide uses real logos. Block Apps lists use the phone's real icons, then your PNG. Allow button no longer overlaps text.
- Put the PNGs listed in LOGOS_NEEDED.md in assets/images/.

Backend: send the new Node.js zip too (focus.js, stats.js, extras.js changed).

NOT compiled here. Run flutter pub get, flutter analyze, then build; send me any error text.
