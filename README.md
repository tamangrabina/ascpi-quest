# ASCPi Quest (v1.6.0)

A free, open-source, multi-device Flutter study RPG built for **Raveena** to prepare for the **MLS(ASCPi)** licensing exam — built natively for **Windows x64**, **Windows ARM64**, **macOS**, **Linux x64**, **Android (Phone & Tablet)**, **iOS (iPhone & iPad)**, and **Flutter Web Preview**.

---

## Releases & Downloads (Raveena's GitHub)

Download the latest versioned installer directly from **https://github.com/tamangrabina/ascpi-quest/releases** (or update automatically in-app via **Settings → App Updates**):

| Platform | Release Asset | How to Install & Update |
| --- | --- | --- |
| **Windows x64** *(Laptop / PC)* | `ascpi-quest-v<VERSION>-windows-x64-setup.exe` | Run the Inno Setup installer (`PrivilegesRequired=lowest`, installs to `%LOCALAPPDATA%\Programs\ASCPiQuest`, zero UAC prompts). Updates silently in place from **Settings → App Updates** while keeping all progress in `%APPDATA%`. |
| **Windows ARM64** *(Surface / Snapdragon)* | `ascpi-quest-v<VERSION>-windows-arm64-setup.exe` *(or `.zip`)* | Run the ARM64 installer (or extract the ARM64 bundle). Auto-updater detects ARM64 automatically. |
| **macOS** *(Apple Silicon & Intel)* | `ascpi-quest-v<VERSION>-macos.dmg` | Open the `.dmg` and drag **ASCPi Quest** into Applications. |
| **Linux x64** | `ascpi-quest-v<VERSION>-linux-x64.tar.gz` | Extract (`tar -xzf ascpi-quest-v<VERSION>-linux-x64.tar.gz`) and run `./ascpi_quest`. |
| **Android** *(Phone & Tablet)* | `ascpi-quest-v<VERSION>-android.apk` | Download and tap to install (enable *"Install unknown apps"* once). Update directly in-app via **Settings → App Updates**. |
| **iOS** *(iPhone & iPad)* | `ascpi-quest-v<VERSION>-ios-unsigned.ipa` | Install **free** (no $99/yr Apple Developer account) using **AltStore** or **Sideloadly** with your personal Apple ID. |
| **Web Preview** *(No Install)* | Live GitHub Pages | Open **https://tamangrabina.github.io/ascpi-quest/** — click **Reload** when a new version goes live. |

---

## Key Features
- **Real Offline Sherpa-ONNX Kokoro-82M (`int8`) Voice Engine:** Streams and extracts the real `kokoro-int8-multi-lang-v1_0.tar.bz2` archive from `k2-fsa/sherpa-onnx`, verifies `model.int8.onnx`, `voices.bin`, `tokens.txt`, and `espeak-ng-data/` on disk, initializes `sherpa_onnx.OfflineTts` in a dedicated background Isolate, encodes valid RIFF PCM16 WAV files with per-mascot pitch & speed tuning, and plays real audio on every OS (with Web WASM + Web Speech fallback on Web).
- **12 Permanently Locked Distinct Mascot Voices:** `am_adam` (Utsav), `am_onyx` (Ram), `af_heart` (Shanti Maya), `af_sarah` (Sabina), `af_nicole` (Sunita), `af_sky` (Anita), `bf_emma` (Lab Princess), `am_puck` (Micro-Web), `af_aoede` (Pocket-Bot), `bm_lewis` (Lord Amnesia), plus authentic `kale_bark.wav` & `gopi_squawk.wav` SFX.
- **In-App Multi-Arch GitHub Auto-Updater:** Quiet background check on startup + **Settings → App Updates** detecting OS & CPU architecture (Windows x64/ARM64, macOS, Linux, Android, iOS, Web).
- **1,301 Verified Clinical MCQs & 708 Flashcards + Natural Reader PDF Tab:** Full MLS(ASCPi) & Categorical Skill Tree + dedicated `Reader` tab with real-time sentence highlighting & cross-device synced bookmarks.
