# ASCPi Quest (v1.3.0)

A free, open-source, multi-device Flutter study RPG built for **Raveena** to prepare for the **MLS(ASCPi)** licensing exam — featuring a **Duolingo-style winding S-curve Skill Tree**, **1,301 verified original clinical MCQs**, **708 flashcards**, a dedicated **Natural Reader PDF/TXT Voice Tab**, **Sherpa-ONNX multi-speaker voices (Windows, Android, iOS & Web WASM)**, and **authentic Nepali/Tamang family & pet mascots** roaming full-screen!

---

## Releases & Downloads (Raveena's GitHub)

Download the latest versioned release directly from **https://github.com/tamangrabina/ascpi-quest/releases** (or from the **Actions** tab artifacts):

| Platform | Release Asset | How to Install & Run |
| --- | --- | --- |
| **Web Preview** *(Phone, Tablet, Laptop)* | Live GitHub Pages | Open **https://tamangrabina.github.io/ascpi-quest/** — zero install required! |
| **Windows x64** | `ascpi-quest-v<VERSION>-windows-x64.zip` | Unzip and run `ascpi_quest.exe`. On first run, click **More info → Run anyway** on SmartScreen (or double-click `ASCPiQuest-FamilyTrust.cer` once to trust locally). |
| **Android** *(Phone & Tablet)* | `ascpi-quest-v<VERSION>-android.apk` | Download and tap to install (enable *"Install unknown apps"* once; if Play Protect prompts, tap **More details → Install anyway**). |
| **iOS** *(iPhone & iPad)* | `ascpi-quest-v<VERSION>-ios-unsigned.ipa` | Install **free** (no $99/yr Apple Developer account needed) using **AltStore** or **Sideloadly** with your personal Apple ID, or sign in Xcode. |

> **Creating a New Versioned Release:** Push a tag (`git tag v1.3.0 && git push origin v1.3.0`) OR go to **Actions → Build All Platforms → Run workflow** and enter a version number (e.g., `1.3.0`). GitHub Actions compiles Windows x64, Android APK, and iOS IPA and publishes them together with `SHA256SUMS.txt`.

---

## Highlights
- **Duolingo-Style Winding Skill Tree (`Learn` tab):** Curved vertical S-path with 3D pressable nodes (Locked / Active Pulsing / Completed Gold / Crowned), Milestone Treasure Chests, Unit Boss Battles, Daily XP Goal Ring, Streak + Freezes, Hearts, and Combo Fever Mode (`3x` Focus / `5x+` Golden Lab Fever).
- **Natural Reader Voice Tab (`Reader` tab):** Preloaded with all 7 ASCPi study guides (1,301 MCQs + 708 flashcards) PLUS **"Import PDF / TXT"** (`file_picker`), live sentence highlighting & smooth auto-scroll, Play/Pause, Prev/Next, Skip ±15s, Speed `0.75x–1.75x`, Voice Selector, Keep Screen Awake, and synced cross-device reading position.
- **Sherpa-ONNX Multi-Speaker Voices Across All Platforms:** Background Isolate synthesis on Native + Web WASM bridge (`sherpa_onnx_web` / `web/sherpa_tts_bridge.js`) with automatic gender-matched Web Speech emergency fallback, and automatic optimal speaker auto-tagging for all 12 mascots on download.
- **Authentic Nepali/Tamang Family & Pet Mascots:** Ram (no glasses, Tamang waistcoat & topi), Shanti Maya (glasses, *syama* & *pangden* attire), Utsav (emerald Tamang-trimmed jacket), Sabina/Sunita/Anita (distinct Tamang festive outfits & hairstyles), Kale (fluffy black Bhote Kukur with `kale_bark.wav`), Gopi (emerald parrot with `gopi_squawk.wav`), Lab Princess, Micro-Web, Pocket-Bot, and Lord Amnesia — roaming full-screen via a non-blocking `FullScreenMascotOverlay`.
