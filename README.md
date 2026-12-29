# ASCPi Quest (v1.4.0)

A free, open-source, multi-device Flutter study RPG built for **Raveena** to prepare for the **MLS(ASCPi)** licensing exam — optimized natively for **Windows x64 laptops (Inno Setup `.exe` installer)**, **Android phones & tablets**, **iPhone & iPad**, and **Flutter Web Preview**.

---

## Releases & Downloads (Raveena's GitHub)

Download the latest versioned installer directly from **https://github.com/tamangrabina/ascpi-quest/releases** (or update in-app via **Settings → App Updates**):

| Platform | Release Asset | How to Install & Update |
| --- | --- | --- |
| **Windows x64** *(Laptop / PC)* | `ascpi-quest-v<VERSION>-windows-setup.exe` | Run the Inno Setup installer (per-user install to `%LOCALAPPDATA%\Programs\ASCPiQuest`, Start Menu + optional Desktop shortcut, zero UAC admin prompts). Future updates install silently in place from **Settings → App Updates** while keeping all progress in `%APPDATA%`. |
| **Android** *(Phone & Tablet)* | `ascpi-quest-v<VERSION>-android.apk` | Download and tap to install (enable *"Install unknown apps"* once). Update directly in-app via **Settings → App Updates**. |
| **iOS** *(iPhone & iPad)* | `ascpi-quest-v<VERSION>-ios-unsigned.ipa` | Install **free** (no $99/yr Apple Developer account) using **AltStore** or **Sideloadly** with your personal Apple ID. |
| **Web Preview** *(No Install)* | Live GitHub Pages | Open **https://tamangrabina.github.io/ascpi-quest/** — click **Reload** when a new version goes live. |

---

## Key Features
- **Laptop & Desktop Native UX:** Clean sidebar navigation, `window_manager` window sizing (`1280×820`, min `920×640`), crisp hover states, comfortable reading widths, and keyboard shortcuts (`Space` = play/pause Reader, `1–4` = answer MCQs, `Enter` = next, `Esc` = close mascot overlay).
- **In-App GitHub Auto-Updater:** Quiet background check on startup + **Settings → App Updates** card querying `tamangrabina/ascpi-quest/releases/latest` across Windows (silent `/SILENT /NORESTART` update + relaunch), Android (APK download + installer), iOS (release page & AltStore guide), and Web (service worker reload).
- **Kokoro-82M (`int8`) Multi-Speaker Sherpa-ONNX Voices:** Background Isolate synthesis with sentence lookahead buffering and permanently locked natural voice mappings (`am_adam`, `am_onyx`, `af_heart`, `af_sarah`, `af_nicole`, `af_sky`, `bf_emma`, `am_puck`, `af_aoede`, `bm_lewis`), plus authentic `kale_bark.wav` & `gopi_squawk.wav` SFX.
- **1,301 Verified Clinical MCQs & 708 Flashcards + Natural Reader PDF Tab:** Full MLS(ASCPi) & Categorical Skill Tree + dedicated `Reader` tab with real-time sentence highlighting & cross-device synced bookmarks.
