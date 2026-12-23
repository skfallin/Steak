<!-- Improved compatibility of back to top link: See: https://github.com/othneildrew/Best-README-Template/pull/73 -->
<a id="readme-top"></a>

<!-- PROJECT SHIELDS -->
[![Contributors][contributors-shield]][contributors-url]
[![Forks][forks-shield]][forks-url]
[![Stargazers][stars-shield]][stars-url]
[![Issues][issues-shield]][issues-url]
[![PolyForm Noncommercial 1.0.0][license-shield]][license-url]

<!-- PROJECT LOGO -->
<br />
<div align="center">
  <a href="https://github.com/skfallin/Steak">
    <img src="Documentation/SteakIcon.png" alt="Steak app icon" width="96" height="96">
  </a>

  <h3 align="center">Steak</h3>

  <p align="center">
    iPhone food journal for logging meals from dish photos, product barcodes, Open Food Facts searches, or manual entries.
    <br />
    <a href="https://github.com/skfallin/Steak/tree/main/Documentation"><strong>Explore the docs »</strong></a>
    <br />
    <br />
    <a href="https://github.com/skfallin/Steak/issues/new?labels=bug">Report Bug</a>
    &middot;
    <a href="https://github.com/skfallin/Steak/issues/new?labels=enhancement">Request Feature</a>
  </p>
</div>

<!-- TABLE OF CONTENTS -->
<details>
  <summary>Table of Contents</summary>
  <ol>
    <li>
      <a href="#about-the-project">About The Project</a>
      <ul>
        <li><a href="#the-pan">The Pan</a></li>
        <li><a href="#features">Features</a></li>
        <li><a href="#built-with">Built With</a></li>
        <li><a href="#architecture">Architecture</a></li>
        <li><a href="#typography">Typography</a></li>
        <li><a href="#privacy">Privacy</a></li>
        <li><a href="#open-food-facts-attribution-and-data-license">Open Food Facts Attribution and Data License</a></li>
        <li><a href="#health-disclaimer">Health Disclaimer</a></li>
      </ul>
    </li>
    <li>
      <a href="#getting-started">Getting Started</a>
      <ul>
        <li><a href="#prerequisites">Prerequisites</a></li>
        <li><a href="#installation">Installation</a></li>
        <li><a href="#time-sensitive-notifications">Time Sensitive Notifications</a></li>
        <li><a href="#development">Development</a></li>
      </ul>
    </li>
    <li>
      <a href="#usage">Usage</a>
      <ul>
        <li><a href="#configuring-anthropic">Configuring Anthropic</a></li>
        <li><a href="#configuring-a-local-model-ollama-lm-studio">Configuring a Local Model (Ollama, LM Studio)</a></li>
        <li><a href="#background-upload">Background Upload</a></li>
      </ul>
    </li>
    <li><a href="#roadmap">Roadmap</a></li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#contact">Contact</a></li>
    <li><a href="#acknowledgments">Acknowledgments</a></li>
  </ol>
</details>

<!-- ABOUT THE PROJECT -->
## About The Project

Steak is an iPhone food journal for logging meals from dish photos, product barcodes, Open Food Facts searches, or manual entries. Its source is available under a noncommercial license; it is not OSI-approved open source software.

<p align="center">
  <img src="Documentation/Screenshots/home-light.png" alt="Home in light mode: a steak sizzling in a pan above the 993 calories left, with macro progress below" width="240">
  <img src="Documentation/Screenshots/home-dark.png" alt="Home in dark mode: the steak is well done and says Tadààà!" width="240">
  <img src="Documentation/Screenshots/calendar.png" alt="Calendar open over Home, with a dot under each day that has food logged" width="240">
</p>

### The Pan

Home opens on a steak in a pan, and the steak cooks as you eat. It starts the day raw, is well done as you close in on your goal, and chars if you go past it.

<p align="center">
  <img src="Documentation/Screenshots/doneness.png" alt="The same card at five moments of the day: raw, rare, medium, well done and burnt" width="100%">
</p>

| Doneness | Share of the goal eaten | What you might hear |
| --- | --- | --- |
| `Cruda` (raw) | up to 8% | *Muuu?* |
| `Al sangue` (rare) | up to 40% | *Sfriiigolo!* |
| `Media` (medium) | up to 70% | *Rosa al cuore!* (pink at heart) |
| `Ben cotta` (well done) | up to 100% | *Un piatto, prego!* (a plate, please) |
| `Bruciata` (burnt) | over | *Ehm… fumo io?* (is that me smoking?) |

The steak only ever jokes about itself, never about the person eating.

<p align="center">
  <img src="Documentation/Screenshots/pan-toss.webp" alt="Two tosses: a flick turns the steak over once, a harder one sends it around one and a half times and it says Mi gira la testa!" width="300">
  <img src="Documentation/Screenshots/pan-burn.webp" alt="Touching the metal: TSSS!, oil jumps, and the steak says Usa il manico!" width="300">
</p>

- **Grab the handle.** The pan follows your finger with some weight to it. Flick up and the steak leaves the pan when your hand slows down, as it does on a real stove, then lands on its other side. Flick harder and it goes around one and a half times: *Mi gira la testa!* (my head is spinning). Lift slowly and it stays put.
- **Touch the metal and it burns.** *TSSS!* The oil jumps and the steak has advice: *Usa il manico!* (use the handle).
- **Keep flicking** and the card starts counting: ×3, ×4, ×5. The steak calls out a title along the way (*Rampage!*, *Going insane!*), a kitchen bell rings, and the flames stay up until you stop for two and a half seconds.
- **Log some food** and the steak gets tossed for you. The number changes when it lands.
- **Leave it alone** and it finds something to do: it slides, sizzles, or lifts an edge to check underneath. There are eight of these, dealt like a shuffled deck, so you see them all before the deck starts over. After about twelve seconds the pan settles.

Tossing never changes your calories. The number and the progress bar always sit below the pan, and VoiceOver reads the calories and the doneness. With Reduce Motion on, nothing flies: the steak goes straight to its new doneness.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Features

- **Photo of the dish (`Foto al piatto`):** Take a photo or pick one or more photos from the library, add optional free-text context and preparation chips (`Fritto`, `Con olio/burro`, `Con salsa`, `Ne ho mangiato metà`, `Porzione abbondante`), and submit for background analysis by a user-configured AI vision model (Anthropic or any OpenAI-compatible endpoint). When ready, the app notifies you (or opens the review sheet if in the foreground), lets you answer clarifying questions if needed (up to 2 rounds), review per-ingredient calories and macros, edit grams directly, confirm the entry, or request an AI correction.
- **Barcode scanning:** Focused on GTIN product codes (`EAN-13`, `EAN-8`, and `UPC-E`). Generic QR codes and internal store codes are intentionally unsupported because they are not reliable product identifiers.
- **Open Food Facts lookup:** Explicit, submit-to-search lookup with a local request guard that respects documented search rate guidance.
- **Meal logging and tracking:** Manual food logging, serving-size suggestions, meal grouping, calorie progress, and macro summaries.
- **Day and meal export (Image or PDF):** Export the full day or a single meal in two detail levels — **Simple** (`Semplice`: one row per dish with portion, kcal, and macros) or **Detailed** (`Dettagliata`: adds each photo dish's ingredients with grams, kcal, and macros) — as a **PNG image** (`ImageRenderer`) or a **paginated A4 PDF** (`SharePDF`), with a live preview before opening the system share sheet. Photo dishes still awaiting an estimate (queued, analyzing, needing detail, or failed) are omitted from the export with a note.
- **Calendar with logged days:** Jump to any past day from the Home header. A dot marks each day that has food in it.
- **Haptics:** A touch that does something answers with a tap, from tossing the steak to saving a meal. Typing, scrolling, and cancelling stay silent.
- **Custom calorie goal:** Directly typed in Profile as an integer in the `1000–6000` kcal range, overriding the calculated target.
- **Local profile and preferences:** SwiftData-backed profile with metric and imperial unit display options and Light, Dark, or System appearance.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Built With

* [![Swift 6][Swift-badge]][Swift-url]
* [![SwiftUI][SwiftUI-badge]][SwiftUI-url]
* [![SwiftData][SwiftData-badge]][SwiftData-url]
* [![iOS 26][iOS-badge]][iOS-url]
* [![Xcode 26.6][Xcode-badge]][Xcode-url]
* [![Open Food Facts API][OFF-badge]][OFF-url]

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Architecture

```text
Steak/
├── Models/           SwiftData models for profiles, food entries, dish analyses, portions, and share summaries
├── Photo/            Background URLSession analysis engine, local notifications, and dish photo storage
├── Services/         Calorie calculations, Open Food Facts client, AI provider settings, Keychain store, request/response handling, and analysis state machine
├── Shared/           Theme, typography registration, appearance, unit display, and common helpers
├── Views/            Onboarding, Home (including the pan, drawn by the Metal shader SteakPan.metal, DiaryCalendar, ShareCard, and ShareExportSheet), Add/scanner, Photo (context, review, settings), and Profile flows
├── Resources/Fonts/  Bundled Space Grotesk variable font (SpaceGrotesk.ttf) and OFL.txt
├── Resources/Sounds/ Bundled pan recordings (CC0) and CREDITS.md
└── Assets.xcassets/  App icon and bundled illustrations
Config/               Info.plist (ATS local networking), Steak.xcconfig, Local.xcconfig.example, and Steak.entitlements
Tests/                Standalone swiftc unit checks run by scripts/check.sh
scripts/              check.sh, migration-check.sh, and fake-vision-server.py
```

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Typography

- **Space Grotesk** (variable font, SIL Open Font License 1.1) is bundled in `Steak/Resources/Fonts/SpaceGrotesk.ttf` alongside `Steak/Resources/Fonts/OFL.txt` and registered at runtime via `CTFontManagerRegisterFontsForURL` (`AppFonts.register()`). It is used for UI copy, labels, forms, meal titles, and navigation titles.
- **SF Pro Rounded** (`Font.steakNumber`) is used for the `steak.` logo and kcal values.
- **Chalkboard SE** (bundled with iOS) is what the steak speaks in.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Privacy

Steak stores your profile, food diary, and dish photos locally on your device. No Steak backend server exists or is contacted.

- **Photo analysis:** When you submit a dish photo, only the downsampled JPEG (at most `1568` px on the long side, target ≤ `300` KB) and your optional context or correction text are sent — directly to the AI provider you selected (Anthropic or your own OpenAI-compatible server). Your profile, food diary, and API key never leave the device (except the API key in the authentication header to your chosen provider).
- **API key storage:** API keys are stored exclusively in the iOS Keychain (`KeychainStore`, service `com.fra.steak.photoAI`) with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` (never synced to iCloud, never included in backups). Keys are never written to `UserDefaults`, SwiftData, or app logs, and are never displayed again after saving. See [Background Upload](#background-upload) for how iOS handles request headers of in-flight background transfers on device.
- **Open Food Facts:** When you submit a typed search or scan a product barcode, that query or code is sent to Open Food Facts along with ordinary network metadata such as your IP address and the app `User-Agent`. Camera frames used for barcode scanning remain local.
- **Exports:** Share card images and PDFs are rendered locally on-device (`ImageRenderer` / `CGContext`) and handed to the system share sheet. The app requests only add-only Photos access (`NSPhotoLibraryAddUsageDescription`) when saving an image to the library. Exported images contain no user name, biometric data, timestamps, or EXIF metadata.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Open Food Facts Attribution and Data License

Product data is provided by [Open Food Facts](https://world.openfoodfacts.org), a collaborative, community-maintained food database. Open Food Facts database contents are available under the [Open Database License (ODbL)](https://opendatacommons.org/licenses/odbl/); individual database contents are available under the [Database Contents License](https://opendatacommons.org/licenses/dbcl/). See Open Food Facts' [license guidance](https://world.openfoodfacts.org/data) for the current attribution and reuse terms.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Health Disclaimer

Steak helps you record food information; it is not medical advice. Nutrition targets and estimates may be incomplete or inaccurate. Consult a qualified health professional for medical, dietary, or treatment decisions.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- GETTING STARTED -->
## Getting Started

Follow these steps to build Steak from source locally.

### Prerequisites

* macOS with Xcode 26.6 or later
* iOS 26.0 SDK (iPhone target)
* An Apple ID or Apple Developer team for device signing
* Python 3 (optional, for `scripts/fake-vision-server.py`)

### Installation

1. Clone the repository:
   ```sh
   git clone https://github.com/skfallin/Steak.git
   cd Steak
   ```
2. Open the Xcode project:
   ```sh
   open Steak.xcodeproj
   ```
3. In Xcode, select the `Steak` target, choose your own signing team (no development team is committed to this repository), select an iPhone simulator or device, and build.

4. For an unsigned command-line Simulator build:
   ```sh
   DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
     xcodebuild -project Steak.xcodeproj \
     -scheme Steak \
     -configuration Debug \
     -destination 'generic/platform=iOS Simulator' \
     CODE_SIGNING_ALLOWED=NO build
   ```

### Time Sensitive Notifications

When a photo analysis needs a clarifying answer while the app is in the background, Steak posts a notification with `interruptionLevel = .timeSensitive`.

`Config/Steak.xcconfig` optionally includes `Config/Local.xcconfig` (git-ignored). To enable the `com.apple.developer.usernotifications.time-sensitive` entitlement (`Config/Steak.entitlements`):

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig
```

This requires a signing team whose provisioning profile includes the Time Sensitive Notifications capability. Without `Config/Local.xcconfig`, the project builds with no signing errors and iOS delivers those notifications at normal (active) priority.

### Development

- **Checks and Simulator build (`scripts/check.sh`):** Runs all standalone macOS `swiftc` checks under `Tests/*.swift` and then performs an unsigned iOS Simulator build:
  ```sh
  ./scripts/check.sh
  ```
  To run a single test file without the Simulator build:
  ```sh
  ./scripts/check.sh Tests/AnalysisChecks.swift
  ```
- **Fake local vision server (`scripts/fake-vision-server.py`):** Simulates an OpenAI-compatible vision endpoint on `127.0.0.1:8089` (override with `--port`) so you can test every photo-analysis state without spending API credits:
  ```sh
  python3 -I scripts/fake-vision-server.py
  ```
  In the app (**Profilo → Analisi foto**), select **Compatibile OpenAI**, set the base URL to `http://127.0.0.1:8089/v1`, enter any model name, and leave the API key empty. Add a case-insensitive marker in the photo's context text to trigger a specific scenario (no marker defaults to `#ok`):
  - `#ok` — valid estimate (3 ingredients, medium confidence)
  - `#domande` — estimate with 2 clarifying questions; sending the answers returns a plain estimate
  - `#529` — HTTP `529` (`overloaded_error`)
  - `#500` — HTTP `500` (`server_error`)
  - `#rotto` — HTTP `200` with `2000 kcal/100 g` (rejected by the app's payload validation)
  - `#lento` — valid estimate after a `20` s delay (for testing backgrounding)
  - `#nocibo` — `is_food = false` (`"è un mazzo di chiavi"`)

  On a correction request, the server preserves ingredient IDs and increases the first ingredient's grams by `50` (up to `3000`). Only the mode, path, and HTTP status are logged to stderr; request headers are never logged.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- USAGE EXAMPLES -->
## Usage

1. **Profile and calorie target:** Complete onboarding to compute a daily calorie target from your profile, or enable **Obiettivo personalizzato** in Profile to type a custom integer goal between `1000` and `6000` kcal. Metric/imperial units and Light/Dark/System appearance can be changed in Profile at any time.

   <img src="Documentation/Screenshots/profile-goal.png" alt="Profile with a typed custom daily calorie goal" width="240">

2. **Logging food:** Open the Add tab (`Aggiungi`) to scan a product barcode (`EAN-13`, `EAN-8`, `UPC-E`), run an explicit Open Food Facts search, or log an entry manually with serving-size adjustments.
3. **Logging a dish by photo (`Foto al piatto`):** Configure an AI provider in **Profilo → Analisi foto** (see below). From the Add tab, take a photo or pick one or more photos from the library, optionally add context notes or preparation chips, choose the meal, and tap **Analizza**. Analysis runs in the background and notifies you when ready. Open the dish from the notification, pending card, or diary to answer any clarifying questions, inspect per-ingredient macros, edit grams directly, request an AI correction, or confirm the dish.
4. **Exporting a day or meal:** When at least one entry is logged for the day, tap the share button in the Home header and choose either the full day or an individual meal. In the export sheet, pick **Semplice** (dishes with portion, kcal, and macros) or **Dettagliata** (adds each photo dish's ingredients with macros) and **Immagine** (PNG) or **PDF**. Photo dishes whose estimate is not ready yet are omitted with a note in the preview and export header.

<p align="center">
  <img src="Documentation/Screenshots/share-day.png" alt="Share card for a full day: total kcal, goal, macros and every meal" width="300">
  <img src="Documentation/Screenshots/share-meal.png" alt="Share card for a single meal" width="300">
</p>

### Configuring Anthropic

1. Create an API key in the [Claude Console](https://console.anthropic.com/). If you have a Claude Max subscription, API credits can be enabled from **claude.ai → Settings → Billing → "API credits"**.
2. **Recommended:** Set a monthly spend limit on your Console workspace before using the key on your phone.
3. In Steak, open **Profilo → Analisi foto**, select **Anthropic**, paste the key, and tap **Salva chiave**.
4. Choose a model:
   - `claude-sonnet-5-6` (**Sonnet 5.6**, default)
   - `claude-haiku-5-5` (**Haiku 5.5**, alternative)

Requests are sent to `https://api.anthropic.com/v1/messages` (`anthropic-version: 2026-10-21`).

### Configuring a Local Model (Ollama, LM Studio)

1. Start a vision-capable model on an OpenAI-compatible server on your LAN (such as Ollama, LM Studio, or vLLM).
2. In Steak, open **Profilo → Analisi foto**, select **Compatibile OpenAI**, and enter:
   - **URL base:** `http://<ip>:<port>/v1` (the app posts to `{base}/chat/completions`)
   - **Nome modello:** the exact model identifier served by your server
   - **Chiave API:** optional (sent as `Authorization: Bearer <key>` only if set)
3. On the first request to a LAN address, iOS prompts for **Local Network** permission (`NSLocalNetworkUsageDescription`).
4. **Transport and schema requirements:**
   - `Config/Info.plist` enables `NSAllowsLocalNetworking`. Plain HTTP (`http://`) is accepted only for local hosts (`LocalNetworkHost.isLocal`): IPv4 loopback (`127.0.0.0/8`), private (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`), and link-local (`169.254.0.0/16`) addresses; IPv6 loopback (`::1`), link-local (`fe80::/10`), and unique local (`fc00::/7`) addresses; `.local` hostnames; and dotless hostnames (such as `localhost` or bare LAN hostnames). Remote hosts require `https://`.
   - Steak always sends `response_format` with `type: "json_schema"` (`strict: true`), so the server must support structured JSON schema outputs (Ollama, LM Studio, and vLLM do).

### Background Upload

All photo analyses are uploaded through a background `URLSession` (`com.fra.steak.photo-analysis`, `sessionSendsLaunchEvents = true`, `isDiscretionary = false`) using `uploadTask(with:fromFile:)` with no separate foreground fallback session. The serialized JSON request body is written temporarily to `Caches/AnalysisUploads/<id>.json` with `.completeFileProtectionUntilFirstUserAuthentication` and deleted on completion, cancellation, or next launch cleanup.

- **App backgrounded or suspended:** iOS continues the upload in the background and wakes the app via `.backgroundTask(.urlSession(...))` (`AnalysisEngine.shared.handleBackgroundEvents()`) to parse the response, save the estimate in SwiftData, and post a local notification.
- **Launch recovery and retries:** On launch, any `.analyzing` item without a live `URLSessionTask` is returned to `.queued` and retried. Transient errors (`server`, `timeout`, `unreachable`) are retried automatically up to `3` attempts (`2` s and `10` s backoff); offline items stay queued and resume when `NWPathMonitor` reports connectivity.
- **Known limits:**
  - Each request has a `120` s timeout.
  - Automatic retry backoff uses an in-process timer (`Task.sleep`); if the app is suspended during a backoff wait, the queued analysis resumes the next time the app becomes active or connectivity changes.
  - Because transfers run through a background `URLSession`, iOS persists the request's HTTP headers — including the API key header (`x-api-key` or `Authorization`) — in the system's background transfer store on device while the transfer is managed by the OS.
  - After a device reboot and before first unlock, the Keychain entry and saved dish photo are unreadable; queued analyses wait until after first unlock.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- ROADMAP -->
## Roadmap

- [x] Photo of the dish (`Foto al piatto`) AI vision analysis with background uploads, clarifying questions, ingredient review, and corrections
- [x] Simple and Detailed day/meal export as PNG image or paginated PDF

See the [open issues](https://github.com/skfallin/Steak/issues) for a list of proposed features and known issues.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- CONTRIBUTING -->
## Contributing

Contributions are welcome for noncommercial use. By submitting a contribution, you agree to license it under the same PolyForm Noncommercial License 1.0.0 that applies to this repository. Please keep changes focused, add validation where practical, provide your own signing team locally, and do not include secrets, signing material, or generated build output.

1. Fork the Project
2. Create your Feature Branch (`git checkout -b feature/your-change`)
3. Commit your Changes (`git commit -m 'Add your change'`)
4. Push to the Branch (`git push origin feature/your-change`)
5. Open a Pull Request

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Top contributors:

<a href="https://github.com/skfallin/Steak/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=skfallin/Steak" alt="contrib.rocks image" />
</a>

<!-- LICENSE -->
## License

Steak is source-available under the [PolyForm Noncommercial License 1.0.0](LICENSE). Commercial use is prohibited unless you receive separate permission from the copyright holder. The required copyright notice appears in [NOTICE](NOTICE).

The repository owner must confirm that they have the rights needed to publish all included assets, including the app icon, before making the repository public.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- CONTACT -->
## Contact

Project Link: [https://github.com/skfallin/Steak](https://github.com/skfallin/Steak)

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- ACKNOWLEDGMENTS -->
## Acknowledgments

* [Open Food Facts](https://world.openfoodfacts.org) — community-maintained food database (ODbL / DbCL)
* [Space Grotesk](https://github.com/floriankarsten/space-grotesk) — variable typeface licensed under the [SIL Open Font License 1.1](Steak/Resources/Fonts/OFL.txt)
* [Freesound](https://freesound.org) — CC0 recordings of the pan, [credited one by one](Steak/Resources/Sounds/CREDITS.md)
* [Best-README-Template](https://github.com/othneildrew/Best-README-Template) — README structure template

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- MARKDOWN LINKS & IMAGES -->
[contributors-shield]: https://img.shields.io/github/contributors/skfallin/Steak.svg?style=for-the-badge
[contributors-url]: https://github.com/skfallin/Steak/graphs/contributors
[forks-shield]: https://img.shields.io/github/forks/skfallin/Steak.svg?style=for-the-badge
[forks-url]: https://github.com/skfallin/Steak/network/members
[stars-shield]: https://img.shields.io/github/stars/skfallin/Steak.svg?style=for-the-badge
[stars-url]: https://github.com/skfallin/Steak/stargazers
[issues-shield]: https://img.shields.io/github/issues/skfallin/Steak.svg?style=for-the-badge
[issues-url]: https://github.com/skfallin/Steak/issues
[license-shield]: https://img.shields.io/badge/License-PolyForm_Noncommercial_1.0.0-lightgrey.svg?style=for-the-badge
[license-url]: https://github.com/skfallin/Steak/blob/main/LICENSE
[Swift-badge]: https://img.shields.io/badge/Swift_6-F05138?style=for-the-badge&logo=swift&logoColor=white
[Swift-url]: https://www.swift.org/
[SwiftUI-badge]: https://img.shields.io/badge/SwiftUI-0D96F6?style=for-the-badge&logo=swift&logoColor=white
[SwiftUI-url]: https://developer.apple.com/xcode/swiftui/
[SwiftData-badge]: https://img.shields.io/badge/SwiftData-147EFB?style=for-the-badge&logo=apple&logoColor=white
[SwiftData-url]: https://developer.apple.com/xcode/swiftdata/
[iOS-badge]: https://img.shields.io/badge/iOS_26-000000?style=for-the-badge&logo=apple&logoColor=white
[iOS-url]: https://developer.apple.com/ios/
[Xcode-badge]: https://img.shields.io/badge/Xcode_26.6-147EFB?style=for-the-badge&logo=xcode&logoColor=white
[Xcode-url]: https://developer.apple.com/xcode/
[OFF-badge]: https://img.shields.io/badge/Open_Food_Facts_API-FF6E14?style=for-the-badge&logo=openfoodfacts&logoColor=white
[OFF-url]: https://world.openfoodfacts.org/
