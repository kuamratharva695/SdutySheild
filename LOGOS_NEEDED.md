# Logo PNG list  ->  put in  assets/images/   (same folder as logo.png and gift_box.png)

Format: PNG, square 256x256 (512x512 is fine), transparent background, exact file names below (lowercase).
If a file is missing the app still works: it shows the logo from the phone's installed app, then a simple icon.

Used on Quiz ("How did you hear about Study Shield?"), Radar intro and the login button:

| File name            | Logo                    | Where                         |
|----------------------|-------------------------|-------------------------------|
| brand_google.png     | Google "G"              | Login button + quiz "Google"  |
| brand_youtube.png    | YouTube                 | Quiz + radar                  |
| brand_playstore.png  | Google Play Store       | Quiz                          |
| brand_chatgpt.png    | ChatGPT                 | Quiz                          |
| brand_whatsapp.png   | WhatsApp                | Quiz                          |
| brand_instagram.png  | Instagram               | Quiz + radar                  |
| brand_reddit.png     | Reddit                  | Quiz + radar                  |
| brand_facebook.png   | Facebook                | Radar                         |
| brand_snapchat.png   | Snapchat                | Radar                         |
| brand_x.png          | X (Twitter)             | Radar                         |
| brand_chrome.png     | Chrome (optional)       | spare                         |
| brand_moj.png        | Moj (optional)          | Block Apps list               |

"Friends / Family" uses a built-in icon (no PNG needed).
The Block Apps lists (on/off switches) always use the REAL icons of apps installed on the phone: nothing to add.
After adding files run:  flutter pub get  then rebuild.
