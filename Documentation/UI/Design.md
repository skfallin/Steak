# Steak UI redesign

## Direction

User brief: maximalist, cartoon-like, red and white, related to the cut of meat in the existing app icon. Antislop was applied during implementation, as requested, without changing project instructions or installing skills.

ENERGY 3 / RHYTHM 2 / MOTION 1, except the steak pan on Home (see the calorie hero). A bold food diary for daily use, with a large calorie focal point, quieter nutrition rows, and restrained interaction feedback.

## Decisions

- Deep meat red and warm white translate the existing icon into legible interface colors.
- Burgundy outlines and solid offset shadows are reserved for raised elements (the calorie hero and buttons), which read like physical stickers. Flat panels, list rows and macro bars are separated by fill alone.
- Typography (2026-12-12, supersedes the New York decision) is a two-font pairing chosen by the user. Text and UI use Space Grotesk (OFL, bundled variable font): buttons, meal titles, food names, labels, forms and navigation titles. Important numbers and the brand use SF Pro Rounded heavy/black (`Font.steakNumber`): the "steak." logo, the kcal number of the calorie card, Assunte/Obiettivo, the big kcal in the portion sheet and onboarding plan, and the kcal and macro totals of the share card. **Single font rule: every kcal value uses `Font.steakNumber`** (heavy/black for hero numbers, semibold on rows, subtotals and the Profile kcal values, never black there); grams, dates and all text stay Space Grotesk. Roles stay native iOS text styles (large-title headings, title2 sections, headline actions, body text) through `Font.steak(_:weight:)`, which scales with Dynamic Type. One exception: the steak's comic bubble is lettered in Chalkboard SE Bold (bundled with iOS), and nothing else uses it. Tab bar labels and the selected value of menu pickers stay in SF: on iOS 26 they ignore the SwiftUI font and the `UITabBarItem` appearance override. Onboarding and brand titles use scalable largeTitle instead of oversized fixed fonts.
- The calorie hero (2026-12-22, supersedes the plain white ring) is the red card with a steak in a pan that breaks out of its top edge, like a sticker with a cream outline. The steak cooks with the day's progress (`Doneness`: Cruda, then up to Bruciata over the goal). The pan is centered on the card; number, unit, doneness, white progress bar and Assunte/Obiettivo sit below it, so progress never depends on reading the picture. The earlier asymmetrical steak silhouette (`SteakCut`) stays removed: it made progress hard to read. Motion: adding food tosses the steak and the number changes only when it lands (Home must be visible, the toss waits for it); a tap makes it hop, a horizontal drag turns the pan, vertical drags scroll the list. Less food, another goal or another day never toss. With Reduce Motion everything is still and values just change. The picture is a Metal shader (`SteakPan.metal`) that stops drawing about 12 seconds after the last movement.
- The steak talks (2026-12-22) through an old-superhero-comic bubble (`SteakBubble`): angular balloon, lightning tail, hard shadow; a yellow spiky one when burnt. It has no face. Lines live in `Doneness.lines`, four per level, and joke about the steak, never about who eats. A line shows when Home appears, after a toss lands and on tap, then leaves after 6 seconds. It is decorative: VoiceOver skips it, it never takes touches, and its text stops growing at xLarge.
- Coming back to Home, or opening another day, with nothing new to cook never shows "+kcal". The pan plays one of eight short acts (`PanAct`: rock, slide, spin, breathe, peek, sizzle, flare, look), shuffled so none returns before all have played. A toss, tap or drag interrupts an act smoothly. With Reduce Motion there are no acts and the bubble only fades.
- The meat motif is the bundled steak PNG (`SteakIllustration`), used on onboarding and the Profile hero. The original app icon is unchanged.
- The cream light theme and burgundy dark theme share the same geometry. Profile > Appearance > Theme offers Light, Dark and System; System is the default. The red-and-white meat illustration keeps its fixed colors in both appearances.
- Red is concentrated in the calorie summary, brand, selected navigation and primary actions; details sit on cream or white.
- Forms retain native editing, validation and pickers. Onboarding no longer shows an inert imperial-unit toggle; its metric behavior is stated explicitly, with units editable later in Profile.
- Navigation uses the native iOS 26 Liquid Glass tab bar with Diary, Add food and Profile, retaining the adaptive red selection tint. The opaque custom panel and its top divider are removed; tab sizing and accessibility are managed by the system. At accessibility text sizes, the calorie summary and macro labels switch to vertical layouts rather than squeeze inside illustration geometry.
- New button and progress animations respect Reduce Motion. The only ornamental motion is the steak pan: it plays a short act, sways and steams for about 12 seconds, then stops.

## Cleanup pass (2026-11-10)

Audit follow-up; the direction above stands, with less decoration.

- Scanner: only EAN-13, EAN-8 and UPC-E are recognised. A code that was just handled is ignored for 3 seconds. An unreadable code shows a transient message instead of blocking the scanner. The camera stops when another tab is shown. A successful scan gives haptic feedback; the torch button reflects its state and is labelled for VoiceOver.
- Lookup: "product has no nutrition data" and "lookup failed" are separate alerts. The first offers a manual form prefilled with barcode, name and brand; the second offers Retry. A barcode already logged locally is reused when Open Food Facts cannot answer.
- Open Food Facts parsing: localized and generic product names, kJ fallback for energy, quantity label in search rows, millilitre servings (treated as grams, see the `shortcut:` comment), and search waits for the rate limiter instead of failing.
- Add food: plain header, flat search rows with brand and quantity, "Add manually" next to the search toggle, portion sheet action pinned at the bottom so it is visible at the medium detent.
- Home: the hero shows the steak pan, what is left, the progress bar, Eaten and Goal; decorative header, icons and the "Foods" stat are gone. Copy is literal ("kcal left", "Nothing logged today").
- Onboarding: the goal step (lose, maintain, gain) was unreachable and is now step 7 of 8.
- Edit entry: grams are editable for manual entries too, and are shown without a trailing ".0".
- Profile: title "Profile"; height and weight show the current value as the prompt and commit when the field loses focus.
- Removed: `SteakCut`, `Theme.cutPaper`, `Theme.cutInk`, `Theme.accentGradient`, the unit placeholder helpers, and the unused Manrope font with its `Configuration/Info.plist` (the app uses the system font).

Verification: Debug simulator build, `git diff --check` and `Tests/FoodPortionChecks.swift` (standalone `swiftc` checks) passed. Home, Add food (search, results, portion sheet, manual form) and Profile were inspected on the iPhone 17 Pro simulator in dark mode. NOT VERIFIED: everything that needs a real camera (scanning, cooldown, torch, haptics, camera stop on tab change, both lookup alerts after a real scan), the onboarding flow and the edit sheet on a real entry, light mode and accessibility text sizes after this pass.

## Italian localization and serif type (2026-11-10)

- The interface is Italian only. Strings are Italian literals in the Swift sources; there is no String Catalog. The project development region is `it` so system-provided UI, dates and number formatting are Italian regardless of the device language. Adding a second language means moving the literals to a String Catalog.
- Enum `label` values were translated; stored raw values are unchanged, so existing data is unaffected. The brand "steak.", "kcal" and the debug seed data stay as they were.
- The default system font was first replaced by New York (system serif) app-wide; that choice was superseded on 2026-12-12 by Space Grotesk plus SF Pro Rounded (see Decisions and the next section).
- Checked in the simulator (dark theme): Diary, Add food, manual food sheet, Profile. Not checked: onboarding, on-device scanner and camera permission texts, edit sheet, alerts, light theme, accessibility text sizes.

## Share card and typed calorie goal (2026-12-12)

- Diary: a share button (`square.and.arrow.up`, VoiceOver "Esporta come immagine"; the 44 pt circle is an `@ScaledMetric`, so it grows with Dynamic Type) sits in the Home header and only shows when today has entries. It opens a confirmation dialog ("Tutta la giornata" plus one button per meal that has entries); the choice is rendered with `ImageRenderer` (scale 3) from `ShareCard` and handed to the system share sheet (`UIActivityViewController`), where "Salva immagine" and Messages/WhatsApp are available. The sheet closes itself when the share sheet finishes (`completionWithItemsHandler`). If `ImageRenderer` returns no image it retries at scale 2 then 1, then shows the alert "Esportazione non riuscita". `NSPhotoLibraryAddUsageDescription` is set in both build configurations (without it "Salva immagine" crashes).
- `ShareCard` is 390 pt wide, always light (`colorScheme` forced, so a dark phone still exports a cream card), and uses `Font.steak(...)` for text and `Font.steakNumber(...)` for the logo and the big numbers. Layout: brand and date, red sticker hero ("Totale giornata", or "Totale pasto" for a single meal so the meal name is not repeated; the number is one line with a minimum scale factor, plus the goal for the whole day only), P/C/G totals in the macro colors, then each meal with its subtotal and every food with portion (caption) and a caption macro line "P x g · C y g · G z g" whose letters use `proteinColor`/`carbsColor`/`fatColor`, newest entry first like Home, and a footer with `SteakIllustration`, "steak." and "il mio diario delle calorie". The big kcal number is `largeTitle` black with Dynamic Type raised for that text only, since no text style is larger.
- Totals and grouping live in `ShareSummary` (checked by `Tests/ShareSummaryChecks.swift`); `finiteSum` and `FoodEntry.portionText` moved there from `HomeView` so the card reuses them.
- Profile: with "Obiettivo personalizzato" on, the stepper is replaced by a number field with a "kcal" suffix (`UnitAwareNumberField`, same prompt/commit-on-focus-loss pattern as height and weight). The field looks editable (value in `Theme.ink`, light blush background, draft prefilled and selected on focus). Only integers in 1000...6000 are saved; anything else is not saved and shows "Inserisci un valore tra 1000 e 6000 kcal" under the field. VoiceOver reads label "Obiettivo giornaliero" and value "… chilocalorie" (the "kcal" suffix is hidden). The keyboard toolbar has a "Fine" button (declared once on the Profile stack, so height, weight and kcal share it) that resigns focus and thereby saves; `onDisappear` saves too. The Spuntini icon is now `takeoutbag.and.cup.and.straw.fill` (`cookie.fill` does not exist); `Tests/ShareSummaryChecks.swift` asserts every `MealType.icon` is a real SF Symbol. Onboarding has no custom goal control, so it is unchanged.

Verification: Debug simulator build, `git diff --check`, `Tests/FoodPortionChecks.swift` and `Tests/ShareSummaryChecks.swift` (standalone `swiftc`) passed. On the iPhone 17 Pro simulator: dialog, whole-day and single-meal export with the system theme set to dark (card stayed light), share sheet with "Salva immagine", the photo-add permission prompt with the Italian text, typing 2345 into the goal field (Home then showed 2345 kcal) and an out-of-range value being ignored. NOT VERIFIED: the image actually landing in Photos, sending through Messages/WhatsApp, VoiceOver on the new button, accessibility text sizes, a day with many entries or very long food names, iPhone SE width, dark theme of the Profile field. (The Spuntini icon `cookie.fill` did not render; replaced, see Review fixes.)

## Space Grotesk and SF Pro Rounded (2026-12-12)

- The New York serif is gone: no `.fontDesign(.serif)` at the root (the root now sets `.font(.steak(.body))`) and no serif anywhere in the sources.
- `Font.steak(_ style, weight:)` returns `Font.custom("Space Grotesk", size:, relativeTo: style)` with the iOS default point size of the style, so Dynamic Type keeps working; the default weight is regular (semibold for `.headline`). `Font.steakNumber(_ style, weight:)` and `Font.steakNumber(size:weight:)` return `.system(design: .rounded)`, heavy by default; the calorie card number is 62 pt black with `.monospacedDigit()`.
- Font file: `Steak/Resources/Fonts/SpaceGrotesk.ttf` (variable, `wght` 300-700, from github.com/google/fonts `ofl/spacegrotesk`) plus `OFL.txt`. The project uses a synchronized root group, so both are bundled automatically (flat in the app bundle). The project generates its Info.plist, so the font is registered at runtime: `AppFonts.register()` in `SteakApp.init` registers only `SpaceGrotesk.ttf` (`Bundle.main.url(forResource:withExtension:)`, `CTFontManagerRegisterFontsForURL(.process)`), ignores `alreadyRegistered`, and in DEBUG asserts the error and that `UIFont(name: "SpaceGrotesk-Light")` resolves (the variable font's default instance name). The `.weight()` modifier does move the variable axis (bold titles and regular body text are clearly different on screen), so no static instances were needed.
- Navigation bar titles are UIKit-drawn: `AppFonts.uiFont` builds a Space Grotesk descriptor with the `wght` variation (700 large title, 600 inline) scaled only by `UIFontMetrics` (the base size is the text style's size at the `.large` category, so it is not scaled twice), used in `UINavigationBar.appearance()`.
- SF Symbol images keep a system font (they were converted back by hand); everything else that had a text style or `design: .serif` was mapped to one of the two fonts.

Verification: Debug simulator build, `git diff --check`, `Tests/FoodPortionChecks.swift` and `Tests/ShareSummaryChecks.swift` (standalone `swiftc`) passed. On the iPhone 17 Pro simulator, light and dark: Home (ring, hero, macros, meals), Add food (camera-denied state), manual food form, Profile with the custom-goal rows; the exported day share card (light); Home at the largest accessibility text size (the hero stays vertical and nothing is clipped). NOT VERIFIED: onboarding (not reachable with the seeded profile, so the rounded plan number there is untested on screen), the single-meal share card with the new fonts, dark Profile below the first screen, VoiceOver, iPhone SE width, medium versus semibold (both look alike at this size), a real device, and the Space Grotesk large title in the Add/Profile navigation bar at accessibility sizes.

Screenshots are in `/Users/fra/.t3/userdata/attachments/steak-font/`: `home-light.png`, `home-meals-light.png`, `add-light.png`, `add-manual-light.png`, `profile-light.png`, `profile2-light.png`, the same set in dark except `profile2`, `home-a11y-xxxl-light.png`, `home-a11y-xxxl-meals-light.png` and `share-card-day.png`.

### Review fixes (2026-12-12)

Verification: Debug simulator build, `git diff --check`, `Tests/FoodPortionChecks.swift` and `Tests/ShareSummaryChecks.swift` passed. On the iPhone 17 Pro simulator (`-uitest-seed`): Home light and dark, Home and Profile at the largest standard text size (export button and Space Grotesk navigation title scale without overflow), whole-day and single-meal cards exported through "Salva immagine" with the Photos permission granted (the images were read back from the simulator photo library), the share sheet closing by itself, the Profile kcal field with the custom goal switched on (background, prefilled value, VoiceOver value "2682 chilocalorie"). NOT VERIFIED: the "Fine" button and the out-of-range message on screen (the simulator never showed the software keyboard, so typing could not be driven), the retry/alert path of `ImageRenderer`, VoiceOver spoken output (only the accessibility tree was read; the hidden "kcal" suffix still appears in the XCTest snapshot), a 5-digit hero, iPhone SE width, Messages/WhatsApp.

Screenshots are in `/Users/fra/.t3/userdata/attachments/steak-fix/`: `home-light.png`, `home-meals-light.png`, `home-dark.png`, `home-xxxl.png`, `profile-xxxl.png`, `profile-kcal-light.png`, `profile-kcal-editable.png`, `card-day-light.png` and `card-meal-light.png`.

## iOS-native pass (2026-12-13)

Replaced custom gestures, panels, inputs and navigation headers with native iOS 26 patterns while keeping the red/cream identity, typography and flat-card hierarchy.

- **Block A (Home and diary):** Home is now a plain `List` (`Theme.paper` background, no `FoodEntrySwipeRow`) with native `.swipeActions` (destructive full-swipe Elimina, gray Modifica), `.contextMenu`, and a shared `FoodEntryRow` with a slot for future status badges. Native navigation bar with Space Grotesk `"steak."` large title, `.navigationSubtitle` for the active day, toolbar calendar (`DatePicker(.graphical)`) and `"Oggi"` button (adds from Aggiungi always log to today), and midnight/foreground refresh (`DayNavigation`). Ring, macros and totals animate with `.contentTransition(.numericText(value:))`. `@Query` filters by `#Predicate` on the selected day; Profile uses `fetchCount`. Export uses `ShareLink` with a lazy `@MainActor`-backed `Transferable` (`ShareCardImage`, 3x/2x/1x fallback, 1x preview), removing `ShareSheet`, `ShareImage` and `exportFailed`. Added a shared undo toast (`ToastCenter`) and removed `.scrollEdgeEffectHidden` from the root `TabView`.
- **Block B (forms and sheets):** Shared `NumericField` (`LabeledContent`, whole-row tap, select-all on focus, `@FocusState` `.next` chain, keyboard `"Fine"` toolbar with bottom clearance) replaces the four per-screen numeric inputs. Shared `NutritionPreview` (now also in `EditFoodEntrySheet`) and adaptive `MealPicker` (stacks/switches to menu at accessibility sizes). Sheets use `presentationDetents`, `interactiveDismissDisabled(isDirty)` with a `"Scarta modifiche?"` dialog, native `.cancellationAction`/`.confirmationAction` toolbars, autofocus, and a `"Giorno"` picker in `EditFoodEntrySheet`. Saving logs shows `"Aggiunto a {Pasto}"` with `"Annulla"`, `.success` haptic and a VoiceOver announcement.
- **Block C (Aggiungi, scanner and search):** Removed the custom drag-up search panel (`SearchPanelAnchors` and `Documentation/UI/FoodSearch.md`) in favour of native `.searchable` with `.searchToolbarBehavior(.minimize)` (submit-to-search, autocorrection/autocapitalization off) and a native navigation bar. The camera branch unmounts while search is open; a paper-coloured top fade replaces the forced dark toolbar/black gradient. Search adds `ContentUnavailableView.search`, error + `"Riprova"`, loading over stale results, cancellable barcode lookup, rate-limit wait status (`"Ancora un attimo…"`), result clearing on empty input, and stacked AX result rows. Camera permissions re-read on `scenePhase == .active`, `.restricted` has its own non-Settings view, system scanner guidance is disabled, `.success` fires on product found (including local fallback), and the `.glass` torch hides on devices without one.
- **Block D (onboarding, accessibility and polish):** Onboarding shortened from 8 to 4 steps (welcome, about you with optional name, activity & goal, plan) with working directional transitions, keyboard `"Avanti"`/`"Fine"` chain, age `Picker`, concentric selection corners, scaled edge fade, and an animated switch into `MainTabView`. Added shared `SectionHeader` (`.isHeader` trait; onboarding step titles keep `.isHeader` at `.title` bold), full `CalorieRing` VoiceOver value, `"Passo X di 4"` progress, `.secondary`/`.tertiary` unified on `Theme.muted` (≥ 5.5:1 contrast), Profile age `Picker` replacing `Stepper`, and whole-row `"Nome"` tap. `MainTabView` uses the iOS 26 `Tab(...)` API; `SteakButtonStyle` is limited to primary actions.
- **Copy pass:** Refined Italian UI strings across Home (day-aware empty states, `"Scegli il giorno"`), forms/pickers (spoken units, `"Facoltativo"`, imperial label matching inches), search/scanner (`"Scrivi per cercare un alimento."`), and toasts (`"Eliminazione non riuscita"`).
- **Final-review fixes:** Switched `"Elimina tutto"` and `"Azzera"` back to a per-object fetch-and-delete loop so Home's `@Query` refreshes immediately; refreshed `lastActive` on foreground midnight; cancelled active barcode lookups when search opens; moved delete-undo restore failures to a toast and unified the VoiceOver toast duration; stripped Open Food Facts `"xx:"` brand prefixes across all trimmed comma-separated parts; tracked and cancelled the rate-limit wait task; guarded onboarding `"Inizia"` against double taps inserting duplicate `UserProfile`s.
- **Final verification fixes:** Fixed the Profile custom-goal label truncation at default size, hid `SteakIllustration` from VoiceOver (meal header icons were already hidden inside the header), and gave search rows spoken units instead of `"kcal/100g"`. Not changed: the keyboard pill over the row *below* the focused field on onboarding step 2 (parked, see below), and the tall empty `"Nome"` input line at AX3, which matches Peso/Altezza and would need a placeholder to shrink.

### Decisions to keep

- `FoodEntryRow` uses `.accessibilityElement(children: .ignore)` with an explicit combined label; any future status badge must extend it.
- Modifica swipe tint is neutral gray so it does not blend with destructive Elimina; `"steak."` stays `Theme.ink` like other native large titles.
- `ToastCenter` is the single haptic source (`ToastStyle.success`/`.warning`) and stays up 10 s under VoiceOver (4.5 s otherwise); `SharePreview` renders at 1x while the exported PNG stays full resolution.
- Inline navigation titles are fixed at 17 pt (matching system capping; Large Content Viewer covers bar items).
- On the onboarding `Età` row, only the value opens the menu picker (native menu `Picker` ignores flexible width); the ~0.4 s press-dim delay on Home `List` rows is accepted as system touch delay to preserve scroll and swipe.
- `PressableRowStyle` stays on Home rows because the clear `listRowBackground` hides the default `List` highlight.
- A row below the focused field may sit under the floating keyboard pill; keeping the focused row clear is the system contract.
- `NumericField` owns select-all-on-focus; `ManualFoodForm` compares `isDirty` against any scan prefill; the imperial height label matches the displayed inch unit.

Verification: `scripts/check.sh` (Debug simulator build, `git diff --check`, and standalone `swiftc` checks: `FoodPortionChecks`, `ShareSummaryChecks`, `DiaryChecks`, `ToastChecks`) passed. On the iPhone 17 Pro (`Steak UI Review`, iOS 26.5, 390×844) simulator in light, dark and AX3: Onboarding (4 steps, progress, keyboard chain, AX3 scroll), Home (native nav bar, ring and AX3 linear layout, combined row labels, native swipe Modifica/Elimina, undo toast restoring the entry), Aggiungi (simulator placeholder, native search with keyboard, AX3), Profilo (native pickers/toggle, AX3 stacking), Riduci movimento + Riduci trasparenza ON across all tabs and onboarding, before/after comparison against `main`, and live Home refresh after `"Elimina tutti gli alimenti"` and `"Azzera l'app e rifai la configurazione"` without relaunch (Edit/Manual/Portion sheets, day navigation and `ShareLink` were verified during per-block reviews). NOT VERIFIED: everything needing a real iPhone—live barcode scan, `.success` haptic, absence of system scanner guidance, torch, barcode lookup `"Annulla"`, offline error + `"Riprova"`, rate-limiter wait message, camera `.restricted` state, live camera permission re-read and return from Settings without relaunch, scanner resume and restart latency after closing search, search capsule tint on first open over the live camera, legibility of the cream top fade/gradient/toolbar over a bright camera image, haptics, real VoiceOver speech/announcements/hints/custom actions/header traits, and re-checking Edit/day navigation/`ShareLink`/contrast in the final tour.

## References and documentation

Lazyweb searches: `calorie tracker food diary`, `food diary dashboard`, mobile. The latter returned strong coverage (0.649 top similarity), with MyFitnessPal and Lose It references describing a calorie-first hierarchy and accessible log/add navigation. These informed content priority, not the visual style. No external report was requested or published.

Framework: Swift 6, SwiftUI, deployment target iOS 26.0; built with Xcode 26.6, simulated on iOS 26.5. Context7 supplied Apple's Shape/Path documentation: https://developer.apple.com/documentation/swiftui/shape/path(in:).

## Verification

Native typography update (2026-09-08): Debug simulator build and `git diff --check` passed. Diary and Profile were visually inspected on the dedicated simulator at the standard text size; the Diary header and calorie summary were also inspected at maximum accessibility text size. The simulator text size was restored, and the updated build was installed and launched on the main iPhone 17 Pro simulator. The historical checks below describe the earlier redesign. Graphify was refreshed. No dependency was added. Xcode emitted only the App Intents metadata notice for this build.

- PASS: Debug simulator build using `xcodebuild`, no Swift compile errors.
- PASS: `git diff --check`.
- PASS: Graphify AST graph updated with `graphify update .`.
- PASS: Home inspected on iPhone 17 Pro and iPhone 17e, including empty and populated diary states.
- PASS: Maximum accessibility text size inspected on iPhone 17e; the discovered calorie-label collision was corrected with an adaptive layout.
- PASS: Diary, Add food and Profile destinations exercised through the simulator UI.
- PASS: Search panel expands/collapses; manual entry opens; Escape dismisses a sheet.
- PASS: Manual test entry saved, increasing consumption from 1,029 to 4,129 kcal and displaying 1,447 kcal over a 2,682 target.
- PASS: Editing an entry's meal from Breakfast to Lunch persists and updates its grouping.
- PASS: Camera-denied and simulator-unavailable states inspected; manual entry remains available.
- PASS: Core text pairs measured in sRGB: ink/paper 15.05:1, ink/blush 12.03:1, muted/paper 6.85:1, muted/white 7.42:1, white/red 5.59:1, red/paper 5.16:1.
- PASS: No dependency added; models and service calculation/network logic unchanged.
- NOT VERIFIED: Physical barcode capture and torch, live product lookup/portion save, all destructive actions, complete VoiceOver/hardware-keyboard traversal, and every screen at every text size. This is not a claim of exhaustive accessibility certification.

The repository has no test target, formatter configuration or linter task. Xcode reports existing app-icon catalog warnings on a clean build and an App Intents metadata notice; these do not prevent compilation.

## Antislop delivery review

- PASS R-02/R-16: no em-dash copy or generic AI marketing claims introduced.
- PASS R-17/R-18/R-36/R-38: UI totals come from stored data; no social proof or statistics fabricated. Screenshots with foods use the existing debug seed in a dedicated simulator and are test illustrations, not user nutrition records.
- PASS R-20/R-23/R-30/R-31: the user's meat-icon direction is implemented with explicit palette, typography, layout and illustration reasons above; no other product's aesthetic is copied.
- PASS R-24/R-26: the three navigation items target existing screens; new controls have actions; the inert onboarding unit selector was removed.
- PASS R-25: explicit brand text colors pass AA in the measured pairs above. Native system placeholder/disabled styling remains native.
- PASS R-27: empty diary, search loading/error, save alerts, permission denial and scanner failure branches are retained.
- PASS R-33/R-34: UI changes were authored directly in Swift; the fixed light theme is consistent across sheets.
- PASS R-35 (build/run portion): simulator build and visible app operation verified. Exhaustive interaction coverage remains NOT VERIFIED as listed above.
- PASS purpose/liveliness: focal calorie card with the cooking steak, steak illustration, outlined raised controls, varied content hierarchy, and explicit dials give the product a specific identity.
- NOT VERIFIED R-03/R-32 full coverage: representative phone sizes, maximum-text Home and sheet dismissal were exercised; exhaustive breakpoints and keyboard traversal were not.

## Screenshots

- `home-empty.png`: final build on iPhone 17 Pro with the existing empty diary.
- `home.png`: standard Home, debug sample foods.
- `onboarding.png`: fresh onboarding, no sample profile.
- `home-accessibility.png`: maximum accessibility text, debug sample foods.
- `diary.png`: food groups after editing a sample entry.
- `scanner.png`: denied camera state, search/manual entry still available.
- `profile.png`: profile in the shared red/cream language.

## Changed source files

`Steak/Shared/GlassStyle.swift`, `Steak/SteakApp.swift`, `Steak/Views/Home/HomeView.swift`, `Steak/Views/Home/CalorieCard.swift`, `Steak/Views/Home/EditFoodEntrySheet.swift`, `Steak/Views/Add/AddView.swift`, `Steak/Views/Add/ManualFoodForm.swift`, `Steak/Views/Add/PortionPickerSheet.swift`, `Steak/Views/Onboarding/OnboardingView.swift`, `Steak/Views/Profile/ProfileView.swift`.

The pre-existing uncommitted view changes and edit-entry implementation were retained. The dedicated `Steak UI Review` simulator was shut down after verification; the main iPhone 17 Pro simulator has the final build open. No commit or push was made.
