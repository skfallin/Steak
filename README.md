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
    iPhone food journal for logging meals from product barcodes, Open Food Facts searches, or manual entries.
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
      </ul>
    </li>
    <li><a href="#usage">Usage</a></li>
    <li><a href="#roadmap">Roadmap</a></li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#license">License</a></li>
    <li><a href="#contact">Contact</a></li>
    <li><a href="#acknowledgments">Acknowledgments</a></li>
  </ol>
</details>

<!-- ABOUT THE PROJECT -->
## About The Project

Steak is an iPhone food journal for logging meals from product barcodes, Open Food Facts searches, or manual entries. Its source is available under a noncommercial license; it is not OSI-approved open source software.

<p align="center">
  <img src="Documentation/Screenshots/home-light.png" alt="Home in light mode: remaining calories ring and macro progress" width="240">
  <img src="Documentation/Screenshots/home-dark.png" alt="Home in dark mode" width="240">
  <img src="Documentation/Screenshots/profile-goal.png" alt="Profile with a typed custom daily calorie goal" width="240">
</p>

### Features

- **Barcode scanning:** Focused on GTIN product codes (`EAN-13`, `EAN-8`, and `UPC-E`). Generic QR codes and internal store codes are intentionally unsupported because they are not reliable product identifiers.
- **Open Food Facts lookup:** Explicit, submit-to-search lookup with a local request guard that respects documented search rate guidance.
- **Meal logging and tracking:** Manual food logging, serving-size suggestions, meal grouping, calorie progress, and macro summaries.
- **Image export (share card):** A button on Home exports either the full day or a single meal as an image. The card includes the `steak.` logo and date, total kcal (plus the daily goal when exporting the full day), total macros, and meals with food items, portions/grams, kcal, and P/C/G breakdown. Images are rendered on-device via `ImageRenderer` and presented in the system share sheet to save to Photos or send to another app.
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
├── Models/           SwiftData models for profiles, food entries, portions, and share summaries
├── Services/         Calorie calculations and Open Food Facts client
├── Shared/           Theme, typography registration, appearance, unit display, and common helpers
├── Views/            Onboarding, Home (including ShareCard), Add/scanner, and Profile flows
├── Resources/Fonts/  Bundled Space Grotesk variable font (SpaceGrotesk.ttf) and OFL.txt
└── Assets.xcassets/  App icon and bundled illustrations
```

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Typography

- **Space Grotesk** (variable font, SIL Open Font License 1.1) is bundled in `Steak/Resources/Fonts/SpaceGrotesk.ttf` alongside `Steak/Resources/Fonts/OFL.txt` and registered at runtime via `CTFontManagerRegisterFontsForURL` (`AppFonts.register()`). It is used for UI copy, labels, forms, meal titles, and navigation titles.
- **SF Pro Rounded** (`Font.steakNumber`) is used for the `steak.` logo and kcal values.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Privacy

Steak stores your profile and food history locally on your device. When you submit a typed search or scan a product code, that query or code is sent to Open Food Facts along with ordinary network metadata such as your IP address and the app `User-Agent`. Camera frames, your profile, and app logs remain local to the device.

Share card images are rendered locally on-device with `ImageRenderer` and handed to the system share sheet (`UIActivityViewController`). The app requests only add-only Photos access (`NSPhotoLibraryAddUsageDescription`) when saving to the library. Exported images contain no user name, biometric data, timestamps, or EXIF metadata.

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

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- USAGE EXAMPLES -->
## Usage

1. **Profile and calorie target:** Complete onboarding to compute a daily calorie target from your profile, or enable **Obiettivo personalizzato** in Profile to type a custom integer goal between `1000` and `6000` kcal. Metric/imperial units and Light/Dark/System appearance can be changed in Profile at any time.
2. **Logging food:** Open the Add tab to scan a product barcode (`EAN-13`, `EAN-8`, `UPC-E`), run an explicit Open Food Facts search, or log an entry manually with serving-size adjustments.
3. **Exporting a share card:** When at least one entry is logged for the day, tap the share button in the Home header and choose either the full day or an individual meal. The card is rendered on-device and opened in the system share sheet to save to Photos or share directly.

<p align="center">
  <img src="Documentation/Screenshots/share-day.png" alt="Share card for a full day: total kcal, goal, macros and every meal" width="300">
  <img src="Documentation/Screenshots/share-meal.png" alt="Share card for a single meal" width="300">
</p>

<p align="right">(<a href="#readme-top">back to top</a>)</p>

<!-- ROADMAP -->
## Roadmap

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
