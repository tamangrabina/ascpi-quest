# ASCPi Quest

A free, open-source, multi-device Flutter study RPG built for **Raveena** to prepare for the **MLS(ASCPi)** licensing exam — featuring **1,301 verified original clinical MCQs**, **708 flashcards**, a **Natural Reader PDF/Text Voice Tab**, **12 distinct multi-speaker Sherpa-ONNX mascot voices**, and a **full-screen roaming Tamang family & pet mascot overlay**.

---

## Where to Download Each Platform Build (Raveena's GitHub)

Every push to `main` on **`tamangrabina/ascpi-quest`** automatically builds all platforms via GitHub Actions:

1. **Web Preview (No Install — Phone, Tablet, Laptop):**
   - Open **https://tamangrabina.github.io/ascpi-quest/**
   - Built automatically by `.github/workflows/deploy_web.yml`. *(Automatic LAN/Cloud sync is disabled on Web; use Settings → Export/Import Progress JSON to transfer saves.)*

2. **Windows x64 (`ascpi-quest-windows-x64.zip`):**
   - Go to **https://github.com/tamangrabina/ascpi-quest/releases** (or **Actions → Build All Platforms → Artifacts**).
   - Download **`ascpi-quest-windows-x64.zip`**, unzip it, and run **`ascpi_quest.exe`**.
   - **Windows SmartScreen Note:** Because free open-source builds don't include a paid EV code-signing license ($200+/yr), Windows SmartScreen may show *"Windows protected your PC"* on the first launch. Click **More info → Run anyway** (or double-click the included `ASCPiQuest-FamilyTrust.cer` once to trust it on your own PC). If you later obtain a code-signing `.pfx`, add `WINDOWS_CERT_BASE64` and `WINDOWS_CERT_PASSWORD` to GitHub Repository Secrets for automatic Authenticode signing!

3. **Android Phone & Tablet (`ascpi-quest-android.apk`):**
   - Go to **https://github.com/tamangrabina/ascpi-quest/releases** and download **`ascpi-quest-android.apk`**.
   - Tap the file to install (allow *"Install unknown apps"* for your browser once; if Play Protect prompts because it's installed outside the Play Store, tap **More details → Install anyway**).
   - **Persistent Signing Tip (Free!):** To keep the exact same Android signature across future updates without uninstalling, generate a `.jks` keystore once with `keytool` and add `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_STORE_PASSWORD`, and `ANDROID_KEY_PASSWORD` in GitHub Repository Settings → Secrets → Actions.

4. **iPhone & iPad (`ascpi-quest-ios-unsigned.ipa`):**
   - Go to **https://github.com/tamangrabina/ascpi-quest/releases** (or Actions Artifacts) and download **`ascpi-quest-ios-unsigned.ipa`**.
   - Install for **free** (no $99/yr Apple Developer account needed) using **AltStore** or **Sideloadly** with your personal Apple ID, or sign with Xcode.

---

## Key Features
- **Full MLS(ASCPi) & Categorical Tracks:** Official ASCPi weights (Blood Banking, Chemistry, Hematology/Hemostasis, Microbiology, Urinalysis & Body Fluids, Immunology, Lab Operations), adaptive CAT difficulty, 3-card Flash-Teach warmups, and strict timed Mock Exams.
- **Dedicated "Reader" Tab (Natural Reader Mode):** Import any `.pdf` or `.txt` study file (or read built-in 7-domain ASCPi study guides) with real-time sentence highlighting, smooth auto-scroll, Play/Pause, Prev/Next, Rewind/Skip 15s, Speed `0.75x–1.75x`, Keep Screen Awake, Voice Picker, and cross-device reading position sync.
- **Full-Screen Roaming Mascot Overlay:** Culturally authentic Nepali/Tamang family cast (**Ram** in Tamang waistcoat & topi with no glasses, **Shanti Maya** with glasses in *syama* & *pangden* attire, **Utsav** in emerald Tamang-trimmed jacket, distinct **Sabina / Sunita / Anita** sister squad, fluffy black Bhote Kukur **Kale** with bark SFX, emerald parrot **Gopi** with squawk SFX, plus **Lab Princess**, **Micro-Web**, **Pocket-Bot**, and **Lord Amnesia**).

## Local Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```
