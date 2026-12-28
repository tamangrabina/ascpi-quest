# ASCPi Quest

A free, open-source, multi-device Flutter study RPG built for **Raveena** to prepare for the **MLS(ASCPi)** licensing exam — Duolingo meets a cozy RPG across **Windows x64**, **Android**, **iOS**, and **Flutter Web Preview**.

## Quick Start

```bash
flutter pub get
flutter run -d chrome
```

## Deploying Web Preview to Raveena's GitHub Pages

1. Create a repository named `ascpi-quest` under **Raveena's GitHub account** (not Utsav's).
2. In GitHub repo **Settings -> Pages**, set **Source** to **GitHub Actions**.
3. Push this repository to `main`. The workflow `.github/workflows/deploy_web.yml` automatically analyzes, tests, builds (`flutter build web --release --base-href "/ascpi-quest/"`), and publishes to `https://<raveena-username>.github.io/ascpi-quest/`.

> **Note:** Automatic LAN/Cloud sync is disabled on Flutter Web preview; use Settings -> Export / Import Progress JSON to transfer saves between the Web preview and native devices.

## Swapping In Custom Mascot Artwork

Replace the generated placeholder PNGs with your custom transparent PNG illustrations using the exact same paths:
- `assets/mascots/<name>/face/<expression>.png` (`happy`, `proud`, `wink`, `thinking`, `worried`, `hyped`, `dramatic`)
- `assets/mascots/<name>/body/<pose>.png` (`idle`, `cheering`, `thinking`, `encouraging`, `victory`, `signature_move`)

Characters: `utsav`, `ram`, `shanti_maya`, `sabina`, `sunita`, `anita`, `kale`, `gopi`, `lab_princess`, `micro_web`, `pocket_bot`, `lord_amnesia`.

## Expanding Verified Study Content

- Drop your local PDFs into `resources/` (excluded from Git via `.gitignore` for copyright safety).
- Add original, verified questions and flashcards to `assets/data/<category>.json` following the schema in `lib/models/question.dart`.
- Log any uncertain clinical cutoffs or guideline discrepancies in `REVIEW_NEEDED.md`.
