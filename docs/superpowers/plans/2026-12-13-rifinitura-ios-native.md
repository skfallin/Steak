# Rifinitura iOS-native — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Steak si comporta come un'app iOS 26 nativa (swipe, navigation bar, ricerca, sheet, feedback, accessibilità) senza perdere la propria identità visiva, e lascia pronti i componenti condivisi che userà "Foto al piatto".

**Architecture:** La logica pura (giorni, snapshot per l'annulla, toast, parsing numerico) va in `Steak/Models` e `Steak/Services`, in file solo Foundation/Observation, così i check standalone con `swiftc` la coprono. I componenti SwiftUI condivisi vanno in `Steak/Shared/`. Le schermate vengono riscritte sui componenti di sistema: `List` + `swipeActions`, `.searchable`, toolbar, `ShareLink`, `presentationDetents`. Il progetto Xcode usa cartelle sincronizzate: un file nuovo sotto `Steak/` entra nel target da solo.

**Tech Stack:** SwiftUI, SwiftData, Observation, iOS 26.0, Swift 6.0, nessuna dipendenza nuova.

**Spec:** `docs/superpowers/specs/2026-12-13-rifinitura-ios-native-design.md` (va letta insieme a questo piano).

## Global Constraints

- Deployment target iOS 26.0, `SWIFT_VERSION = 6.0`, solo iPhone, solo verticale.
- Stringhe UI in italiano. Le date mostrate usano `Locale(identifier: "it_IT")`.
- Identità visiva invariata: colori `Theme`, Space Grotesk + SF Pro Rounded, `Font.steakNumber` per ogni kcal, contorni bordeaux (`Documentation/UI/Design.md`).
- `SteakButtonStyle` solo sulle azioni primarie; toolbar, swipe e barre usano lo stile di sistema.
- Nessuna modifica allo schema SwiftData (`FoodEntry`, `UserProfile`): `SteakApp` fa `fatalError` se il container fallisce.
- Ogni animazione è una spring di sistema (`.smooth`, `.snappy`, `.spring`) e con Riduci movimento diventa `nil` oppure una dissolvenza.
- Ciò che si aggiunge dalla tab Aggiungi va **sempre su oggi**.
- Nessun testo per l'utente è definitivo finché non passa il Task 14 (copy).
- Ogni task termina con `scripts/check.sh` verde: check standalone + build del simulatore.
- Branch: `feat/rifinitura-ios`, creato da `design/rifinitura-ios-e-foto`, che contiene già spec e piano. Un merge unico su `main` alla fine, dopo `qa-security`.

## Review Focus

1. **Annulla dopo l'eliminazione, poi un'altra eliminazione entro 5 s.** Il primo toast viene sostituito. "Annulla" ripristina solo l'ultima voce, la prima resta eliminata e nessun timer vecchio chiude il toast nuovo. → `Tests/ToastChecks.swift` (Task 2).
2. **App riaperta dopo mezzanotte.** Se il Diario mostrava "oggi", passa al nuovo oggi. Se l'utente stava guardando apposta un altro giorno, resta lì. → `Tests/DiaryChecks.swift` (Task 1).
3. **Voce ripristinata con "Annulla".** Ha lo stesso id, giorno, pasto, `createdAt` e valori, quindi torna nella stessa posizione del diario e nello stesso giorno, anche se nel frattempo il Diario mostra un altro giorno. → `Tests/DiaryChecks.swift` (Task 1).
4. **Input numerico.** "0,5", " 12 \n", "1e309", "inf", "abc", "" vengono interpretati allo stesso modo in tutte le form (Edit, Manuale, Porzione, Profilo, Onboarding). → `Tests/DiaryChecks.swift` (Task 1, `Units.parseDecimal`).
5. **Ricerca inviata due volte entro 6 s.** La seconda mostra "Ancora un attimo…" e poi i risultati. La prima non sovrascrive mai la seconda. → verifica sul simulatore nel Task 10 (la rete non è testabile standalone).

---

## Comandi comuni

- **Check + build:** `scripts/check.sh`, creato nel Task 0. Expected: una riga `… checks passed …` per ogni file in `Tests/`, poi `** BUILD SUCCEEDED **`.
- **Un solo check:** `scripts/check.sh Tests/DiaryChecks.swift`, che salta la build.
- **Simulatore:** launch args `-uitest-seed`, `-uitest-tab-add`, `-uitest-tab-profile`, `-uitest-search=<testo>`. Gli implementer **non** pilotano il simulatore: eseguono solo `scripts/check.sh`. I passi "sul simulatore" di ogni task li esegue il `frontend-review` a fine blocco, sul device "Steak UI Review" tramite gli strumenti device di T3.

---

## Task 0: branch e script di verifica

**Files:**
- Create: `scripts/check.sh`

**Interfaces:**
- Produces: `scripts/check.sh [file di test]`.
  - Senza argomenti compila ed esegue ogni `Tests/*.swift` con `xcrun swiftc Steak/Models/*.swift Steak/Services/*.swift Steak/Shared/Units.swift <test> -o <tmp>`, poi lancia la build xcodebuild del README con `CODE_SIGNING_ALLOWED=NO` e `-quiet`.
  - Con un argomento esegue solo quel check.
  - Esce con codice ≠ 0 al primo errore.

- [ ] **Step 1:** `git switch design/rifinitura-ios-e-foto && git switch -c feat/rifinitura-ios`. Gli esecutori in worktree usano `superpowers:using-git-worktrees` con questo branch come base.
- [ ] **Step 2:** Scrivi `scripts/check.sh` (bash, `set -euo pipefail`, directory temporanea con `mktemp -d`) e rendilo eseguibile.
- [ ] **Step 3:** Esegui `scripts/check.sh`. Expected: `Share summary checks passed…`, `Food portion checks passed…`, `** BUILD SUCCEEDED **`.
- [ ] **Step 4:** Commit: `chore: add standalone check and build script`.

---

## Blocco A: Home e diario

### Task 1: logica pura di diario, giorni e parsing

**Files:**
- Create: `Steak/Models/DayNavigation.swift`
- Create: `Steak/Models/FoodEntrySnapshot.swift`
- Modify: `Steak/Models/FoodEntry.swift`: aggiungi `accessibilityDescription`
- Modify: `Steak/Shared/Units.swift:43-49`: `parse` privato → `static func parseDecimal(_:)` interno
- Test: `Tests/DiaryChecks.swift`

**Interfaces:**
- Produces:
  - `enum DayNavigation`
    - `static func range(of day: Date, calendar: Calendar = .current) -> Range<Date>`: da inizio giorno a inizio del giorno dopo.
    - `static func subtitle(for day: Date, now: Date = .now, calendar: Calendar = .current) -> String`: "Oggi, 13 dicembre" · "Ieri" · "Sabato 12 dicembre". Se l'anno è diverso da quello di `now`, aggiunge l'anno: "Sabato 13 dicembre 2025".
    - `static func dayAfterBecomingActive(selected: Date, lastActive: Date, now: Date = .now, calendar: Calendar = .current) -> Date`: se `selected` è lo stesso giorno di `lastActive` restituisce `startOfDay(now)`, altrimenti `selected`.
  - `struct FoodEntrySnapshot`
    - `init(_ entry: FoodEntry)`
    - `func makeEntry() -> FoodEntry`: copia id, name, brand, barcode, calories, protein, carbs, fat, grams, servingLabel, `mealTypeRaw` grezzo, day e createdAt.
  - `extension FoodEntry { var accessibilityDescription: String }`: "Yogurt greco, Chobani, 100 g, 130 chilocalorie". La marca è omessa se vuota; usa `portionText` e `calories.kcalText`.
  - `extension Units { static func parseDecimal(_ text: String) -> Double? }`: trim di spazi e a capo, virgola → punto, solo valori finiti. Usato da Edit, Manuale e Profilo.

- [ ] **Step 1: scrivi il test che fallisce** `Tests/DiaryChecks.swift` (`@main struct DiaryChecks`, stile `ShareSummaryChecks`). Usa `var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Rome")!` e date fisse.

```swift
let now = date(2026, 12, 13, 21, 0)                       // helper con cal
precondition(DayNavigation.subtitle(for: date(2026,12,13), now: now, calendar: cal) == "Oggi, 13 dicembre")
precondition(DayNavigation.subtitle(for: date(2026,12,12), now: now, calendar: cal) == "Ieri")
precondition(DayNavigation.subtitle(for: date(2026,12,10), now: now, calendar: cal) == "Giovedì 10 dicembre")
precondition(DayNavigation.subtitle(for: date(2025,12,13), now: now, calendar: cal) == "Sabato 13 dicembre 2025")
let r = DayNavigation.range(of: date(2026,3,29,15,0), calendar: cal)   // giorno del cambio d'ora
precondition(r.lowerBound == date(2026,3,29) && r.upperBound == date(2026,3,30))
let afterMidnight = date(2026,12,14,0,30)
precondition(DayNavigation.dayAfterBecomingActive(selected: date(2026,12,13), lastActive: date(2026,12,13,23,0), now: afterMidnight, calendar: cal) == date(2026,12,14))
precondition(DayNavigation.dayAfterBecomingActive(selected: date(2026,12,10), lastActive: date(2026,12,13,23,0), now: afterMidnight, calendar: cal) == date(2026,12,10))

let original = FoodEntry(name: "Yogurt greco", brand: "Chobani", barcode: "123", calories: 130, protein: 16, carbs: 6, fat: 3, grams: 100, servingLabel: "", mealType: .breakfast, day: date(2026,12,10))
original.mealTypeRaw = "brunch"                            // valore sconosciuto: va conservato grezzo
let copy = FoodEntrySnapshot(original).makeEntry()
precondition(copy.id == original.id && copy.day == original.day && copy.createdAt == original.createdAt)
precondition(copy.mealTypeRaw == "brunch" && copy.barcode == "123" && copy.calories == 130 && copy.fat == 3)
precondition(original.accessibilityDescription == "Yogurt greco, Chobani, 100 g, 130 chilocalorie")
precondition(FoodEntry(name: "Mela", calories: 52, protein: 0, carbs: 14, fat: 0, grams: 150, mealType: .snack).accessibilityDescription == "Mela, 150 g, 52 chilocalorie")

precondition(Units.parseDecimal("0,5") == 0.5 && Units.parseDecimal(" 12 \n") == 12)
for bad in ["", "abc", "inf", "NaN", "1e309"] { precondition(Units.parseDecimal(bad) == nil, bad) }
print("Diary checks passed: day subtitle, range, midnight rule, snapshot round-trip, accessibility text, decimal parsing.")
```

- [ ] **Step 2:** `scripts/check.sh Tests/DiaryChecks.swift`. Expected: errore di compilazione, `DayNavigation` non trovato.
- [ ] **Step 3:** Implementa le interfacce sopra.
  - Il sottotitolo usa `Date.FormatStyle` con `locale: it_IT` e la prima lettera maiuscola.
  - `parseDecimal` sostituisce `parse`; `parseWeightToKg` e `parseHeightToCm` lo chiamano.
- [ ] **Step 4:** `scripts/check.sh`. Expected: tutti i check passano e la build riesce.
- [ ] **Step 5:** Commit: `feat: add day navigation, entry snapshot and shared decimal parsing`.

### Task 2: toast condiviso con Annulla

**Files:**
- Create: `Steak/Services/ToastCenter.swift` (solo Foundation + Observation)
- Create: `Steak/Shared/ToastOverlay.swift`
- Modify: `Steak/SteakApp.swift`: `MainTabView` crea il `ToastCenter`, lo mette nell'environment e mostra l'overlay sopra la tab bar
- Test: `Tests/ToastChecks.swift`

**Interfaces:**
- Produces:
  - `@MainActor @Observable final class ToastCenter`
    - `enum ToastStyle: Equatable { case success, warning }`
    - `struct Toast: Identifiable, Equatable { let id: UUID; let message: String; let style: ToastStyle; let hasUndo: Bool }`
    - `private(set) var current: Toast?`
    - `func show(_ message: String, style: ToastStyle = .success, undo: (() -> Void)? = nil, duration: Duration = .seconds(4.5))`: sostituisce il toast corrente e il suo undo, poi programma `dismiss(id:)`.
    - `func undo()`: esegue l'undo del toast corrente una sola volta e chiude il toast.
    - `func dismiss(id: UUID)`: chiude il toast solo se `current?.id == id`.
  - `struct ToastOverlay: View`
    - Legge `@Environment(ToastCenter.self)`.
    - Mostra una capsula Liquid Glass con il messaggio e il pulsante "Annulla" (se `hasUndo`).
    - Transizione `.move(edge: .bottom).combined(with: .opacity)`, solo dissolvenza con Riduci movimento.
    - Quando compare: un solo haptic, `.success` o `.warning` secondo `style` (trigger `current?.id`), e `AccessibilityNotification.Announcement(message).post()`. È l'unica fonte di haptic per toast: i chiamanti non ne aggiungono altri.

- [ ] **Step 1: scrivi il test che fallisce** `Tests/ToastChecks.swift`. È un `@main` con `static func main() async` e `MainActor.run` attorno al corpo.

```swift
let center = ToastCenter()
var undone: [String] = []
center.show("Eliminato", undo: { undone.append("A") }, duration: .seconds(60))
let first = center.current!.id
center.show("Eliminato", undo: { undone.append("B") }, duration: .seconds(60))
center.dismiss(id: first)                                  // il timer vecchio non chiude il nuovo
precondition(center.current?.message == "Eliminato" && center.current?.id != first)
center.undo(); center.undo()
precondition(undone == ["B"] && center.current == nil, "solo l'ultimo undo, una volta sola")
center.show("Aggiunto a Pranzo")
precondition(center.current?.hasUndo == false)
print("Toast checks passed: replacement, stale timer, single undo, no-undo toast.")
```

- [ ] **Step 2:** `scripts/check.sh Tests/ToastChecks.swift`. Expected: errore di compilazione, `ToastCenter` non trovato.
- [ ] **Step 3:** Implementa `ToastCenter`. Il timer è un `Task` che fa `try await Task.sleep(for: duration)` e poi `dismiss(id:)`. Poi implementa `ToastOverlay` e il montaggio in `MainTabView` con `.overlay(alignment: .bottom)` e un padding che tiene il toast sopra la tab bar.
- [ ] **Step 4:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 5:** Commit: `feat: add shared undo toast`.

### Task 3: riga del diario condivisa

**Files:**
- Create: `Steak/Shared/FoodEntryRow.swift`

**Interfaces:**
- Consumes: `FoodEntry.accessibilityDescription` (Task 1).
- Produces: `struct FoodEntryRow<Badge: View>: View`
  - `init(entry: FoodEntry, @ViewBuilder badge: () -> Badge)`, più `init(entry:) where Badge == EmptyView`.
  - Aspetto: quello di `entryCard` attuale (`HomeView.swift` ~289-314). Il badge sta prima delle kcal.
  - Accessibilità: `.accessibilityElement(children: .ignore)`, label = `accessibilityDescription`, hint "Tocca per modificare". "kcal" non viene letto.

- [ ] **Step 1:** Sposta `entryCard` in `FoodEntryRow`, aggiungi lo slot `badge` e i modificatori di accessibilità.
- [ ] **Step 2:** `scripts/check.sh`. Expected: build riuscita. La Home cambia nel Task 4.
- [ ] **Step 3:** Commit: `refactor: extract accessible FoodEntryRow with badge slot`.

### Task 4: Home come `List` con swipe nativo, query per giorno ed eliminazione con Annulla

**Files:**
- Modify: `Steak/Views/Home/HomeView.swift` (riscrittura della struttura; elimina `FoodEntrySwipeRow`, ~316-423)
- Modify: `Steak/Views/Profile/ProfileView.swift:8,217-222,306-320`: conteggio voci ed eliminazione

**Interfaces:**
- Consumes: `DayNavigation.range(of:)`, `FoodEntrySnapshot`, `ToastCenter.show(_:undo:)`, `FoodEntryRow`.
- Produces:
  - `struct DiaryList: View`, privata a `HomeView.swift`, con `init(day: Date, …)` che costruisce `_entries = Query(filter: #Predicate<FoodEntry> { $0.day >= start && $0.day < end }, sort: \.createdAt, order: .reverse)`.
  - Il riepilogo del giorno è `ShareSummary(entries:date:scope: .day, goal:)`, calcolato **una volta** per body. È il `DaySummary` della spec: niente tipo nuovo.

- [ ] **Step 1:** Riscrivi il body della Home.
  - Una `List` con `.listStyle(.plain)`, `.scrollContentBackground(.hidden)` e sfondo `Theme.paper`.
  - Prima sezione: anello, macro e `SteakIllustration` (posizione a scelta del builder), con `listRowInsets` a zero, `listRowBackground(Color.clear)` e `listRowSeparator(.hidden)`.
  - Poi una `Section` per ogni pasto con voci, header `Label(meal.label, systemImage: meal.icon)`.
  - Lo stato vuoto resta, con `SteakButtonStyle`.
  - Le righe sono `FoodEntryRow` con gli spazi della card attuale, tramite `listRowInsets` e `listRowBackground`.
- [ ] **Step 2:** Azioni sulle righe.
  - Swipe: `.swipeActions(edge: .trailing, allowsFullSwipe: true)` con Elimina (`role: .destructive`) e Modifica (`.tint(.steakTint)`).
  - `.contextMenu` con Modifica ed Elimina.
  - Tap sulla riga → `entryBeingEdited = entry`. Lo stato premuto è visibile.
- [ ] **Step 3:** `delete(_:)`.
  - Cattura `FoodEntrySnapshot`, poi `withAnimation { context.delete; save }`.
  - In caso di errore: rollback e l'alert attuale.
  - Se riesce: `toast.show("Eliminato", style: .warning, undo: { insert(snapshot.makeEntry()); save })`. Se il salvataggio dell'undo fallisce, rollback e alert.
  - L'haptic `.warning` arriva dal toast (Task 2): nessun `sensoryFeedback` aggiuntivo in Home.
- [ ] **Step 4:** Numeri animati (M2).
  - "Assunte", l'anello (già fatto in `CalorieRing`) e i valori di `MacroBar` usano `.contentTransition(.numericText(value:))` con `.animation(reduceMotion ? nil : .smooth, value:)`.
  - Nella prima apparizione l'animazione parte da 0. Accettabile: il valore precedente non è persistito.
- [ ] **Step 5:** Profilo (M3).
  - Il conteggio voci diventa `@State entryCount`, aggiornato con `modelContext.fetchCount(FetchDescriptor<FoodEntry>())` in `.onAppear` e dopo le eliminazioni.
  - `wipeEntries` e `resetAll` usano `try modelContext.delete(model: FoodEntry.self)` e rimuovono `@Query allEntries`.
- [ ] **Step 6:** `scripts/check.sh`, poi sul simulatore con `-uitest-seed`:
  - swipe parziale → Modifica/Elimina;
  - full-swipe → la voce sparisce con un'animazione e compare il toast;
  - "Annulla" → la voce torna nello stesso pasto e nella stessa posizione;
  - long press → context menu;
  - tap → sheet di modifica;
  - VoiceOver sulla riga → una sola frase.
- [ ] **Step 7:** Commit: `feat: native diary list with swipe actions and undoable delete`.

### Task 5: navigation bar, navigazione tra i giorni, condivisione nativa

**Files:**
- Modify: `Steak/Views/Home/HomeView.swift`
- Modify: `Steak/Views/Home/ShareCard.swift`: aggiungi `ShareCardImage`
- Modify: `Steak/SteakApp.swift:118`: rimuovi `.scrollEdgeEffectHidden(true, for: .bottom)` dal `TabView` (torna su Aggiungi solo se serve, nel Task 9)

**Interfaces:**
- Consumes: `DayNavigation.subtitle(for:)`, `DayNavigation.dayAfterBecomingActive(…)`, `DiaryList(day:)`.
- Produces: `struct ShareCardImage: Transferable`, con `DataRepresentation(exportedContentType: .png)`.
  - Renderizza `ShareCard` con `ImageRenderer` **solo quando l'utente condivide**, provando le scale 3 → 2 → 1. Se tutte falliscono lancia un errore.
  - Se Swift 6 richiede `Sendable`, il builder sceglie: uno snapshot a valori della card, oppure il rendering sul main actor dentro la closure.
  - Vietato renderizzare tutte le immagini a ogni body.

- [ ] **Step 1:** Navigation bar.
  - Togli `.toolbar(.hidden, for: .navigationBar)` e il `dailyHeader`.
  - `.navigationTitle("steak.")` con large title. Il font arriva dall'appearance in `SteakApp.init`.
  - `.navigationSubtitle(DayNavigation.subtitle(for: selectedDay))`.
- [ ] **Step 2:** Navigazione tra i giorni.
  - `@State selectedDay = startOfDay(now)` e `@State lastActive = Date.now`.
  - In toolbar: un pulsante calendario (`calendar`) che apre un `DatePicker(.graphical, in: ...Date.now)` in popover con `.presentationCompactAdaptation(.popover)`, oppure in uno sheet a scelta del builder.
  - Un pulsante "Oggi", visibile solo se `selectedDay` non è oggi.
  - `onChange(of: scenePhase)`: quando torna `.active`, `selectedDay = dayAfterBecomingActive(selected:lastActive:)`; quando diventa `.background`, `lastActive = .now`.
- [ ] **Step 3:** Condivisione (M8).
  - In toolbar un `Menu`, con icona `square.and.arrow.up` e label "Condividi", che contiene un `ShareLink(item: ShareCardImage(…), preview: SharePreview(…))` per "Tutta la giornata" e uno per ogni pasto con voci.
  - Il menu è visibile solo se il giorno ha voci. Si esporta il giorno selezionato.
  - Elimina `ShareSheet`, `ShareImage`, `sharedImage`, `exportFailed`, `isChoosingExport` e il `confirmationDialog`, insieme ai file o alle dichiarazioni rimaste senza uso (`grep -rn "ShareSheet\|ShareImage" Steak`).
- [ ] **Step 4:** Togli `scrollEdgeEffectHidden` dal `TabView`.
- [ ] **Step 5:** `scripts/check.sh`, poi sul simulatore:
  - il large title collassa allo scroll;
  - il sottotitolo cambia con il giorno;
  - si sceglie ieri → anello e totali di ieri, compare "Oggi";
  - si condivide la giornata e un pasto → si apre il foglio di sistema con l'anteprima PNG;
  - tema chiaro e scuro, AX3.
- [ ] **Step 6:** Commit: `feat: native navigation bar, day navigation and ShareLink export`.

**Fine Blocco A → `frontend-review`** sulle schermate Home e Profilo (diff `main...HEAD` limitato ai file del blocco). I fix vengono applicati e committati prima del Blocco B.

---

## Blocco B: form e sheet

### Task 6: `NumericField` condiviso

**Files:**
- Create: `Steak/Shared/NumericField.swift`
- Modify: `Steak/Views/Home/EditFoodEntrySheet.swift`, `Steak/Views/Add/ManualFoodForm.swift`, `Steak/Views/Add/PortionPickerSheet.swift`, `Steak/Views/Profile/ProfileView.swift` (`UnitAwareNumberField` ~336-416)

**Interfaces:**
- Consumes: `Units.parseDecimal` (Task 1).
- Produces: `struct NumericField: View`
  - `init(_ label: String, text: Binding<String>, suffix: String = "", spokenUnit: String = "", keyboard: UIKeyboardType = .decimalPad, prompt: String = "0")`.
  - Struttura: `LabeledContent` con il campo allineato a destra, nessuna larghezza fissa e tutta la riga toccabile. Il tap ovunque mette a fuoco il campo tramite un `@FocusState` interno.
  - Label VoiceOver: `label`; valore: testo + `spokenUnit`.
  - Focus chain e "Fine": li gestisce il chiamante con `.focused($focus, equals:)`, `.submitLabel(.next)` e `.onSubmit`. Ogni schermata aggiunge **un** `ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Fine") { focus = nil } }`.

- [ ] **Step 1:** Implementa `NumericField`.
- [ ] **Step 2:** Sostituisci le 4 implementazioni.
  - Edit (grammi) e Manuale (grammi, kcal, P, C, G): il parsing passa a `Units.parseDecimal`; `parseOptional` resta per il caso "vuoto = 0".
  - Porzione: quantità.
  - Profilo: `UnitAwareNumberField` mantiene la semantica commit-on-blur, ma usa `NumericField` dentro, e la bozza parte dal valore corrente reale (`prefill`), non da un placeholder.
- [ ] **Step 3:** `scripts/check.sh`, poi sul simulatore:
  - Manuale: Invio passa al campo successivo e "Fine" chiude la tastiera;
  - tap sull'etichetta "Calorie" → focus sul campo;
  - Profilo: modifica del peso → valore salvato;
  - VoiceOver legge "Calorie, 250 chilocalorie".
- [ ] **Step 4:** Commit: `refactor: shared NumericField across forms`.

### Task 7: `NutritionPreview` e `MealPicker` condivisi

**Files:**
- Create: `Steak/Shared/NutritionPreview.swift`, `Steak/Shared/MealPicker.swift`
- Modify: `PortionPickerSheet.swift` (`previewCard`, `macroPill`, picker del pasto), `EditFoodEntrySheet.swift`, `ManualFoodForm.swift`

**Interfaces:**
- Produces:
  - `struct NutritionPreview: View`
    - `init(calories: Double, protein: Double, carbs: Double, fat: Double)`.
    - Aspetto: il `previewCard` attuale, con `.contentTransition(.numericText(value:))` su kcal e macro.
    - Un solo elemento VoiceOver: "{kcal} chilocalorie, proteine {p} grammi, carboidrati {c} grammi, grassi {g} grammi".
  - `struct MealPicker: View`
    - `init(selection: Binding<MealType>)`.
    - `ViewThatFits(in: .horizontal)`: prima il segmented a 4 voci, altrimenti `.menu`. Con taglie accessibili usa sempre `.menu`.
- [ ] **Step 1:** Estrai i due componenti da `PortionPickerSheet` e usali lì.
- [ ] **Step 2:** In `EditFoodEntrySheet` aggiungi `NutritionPreview(scaledNutrition ?? originali)`, che si aggiorna mentre si cambiano i grammi, e usa `MealPicker` anche in Edit e Manuale.
- [ ] **Step 3:** `scripts/check.sh`, poi sul simulatore ad AX3: il selettore del pasto non si tronca e le kcal di Edit cambiano mentre si scrive.
- [ ] **Step 4:** Commit: `feat: shared nutrition preview and meal picker`.

### Task 8: comportamento delle sheet, riga "Giorno" e toast di aggiunta

**Files:**
- Modify: `EditFoodEntrySheet.swift`, `ManualFoodForm.swift`, `PortionPickerSheet.swift`, `Steak/Views/Add/AddView.swift` (detents delle sheet ~221-231), `HomeView.swift` (presentazione della modifica)

**Interfaces:**
- Consumes: `ToastCenter.show(_:undo:)`, `FoodEntrySnapshot`, `NumericField`, `MealPicker`.
- Produces: nessuna interfaccia nuova.

- [ ] **Step 1:** Toolbar e detents.
  - Ogni sheet usa `ToolbarItem(placement: .cancellationAction)` / `.confirmationAction`.
  - Detents: Edit `[.medium, .large]`, Porzione `[.medium, .large]` (già così), Manuale `[.large]`.
  - Autofocus all'apertura: Edit → grammi; Manuale → nome; Porzione → nessuno, la tastiera coprirebbe l'anteprima al detent medio.
- [ ] **Step 2:** Modifiche non salvate.
  - `isDirty`: Edit = pasto, giorno o grammi cambiati; Manuale = almeno un campo non vuoto; Porzione = quantità o pasto diversi da quelli iniziali.
  - `.interactiveDismissDisabled(isDirty)`.
  - "Annulla" con `isDirty` apre un `confirmationDialog("Scarta modifiche?")` con "Scarta" (destructive) e "Continua a modificare".
- [ ] **Step 3:** Riga "Giorno" in Edit.
  - `DatePicker("Giorno", selection:, in: ...Date.now, displayedComponents: .date)` compatto.
  - Al salvataggio: `entry.day = Calendar.current.startOfDay(for: picked)`.
  - `canSave` considera anche il cambio di giorno.
- [ ] **Step 4:** Aggiunta da Porzione e Manuale.
  - Dopo il `save()` riuscito: `toast.show("Aggiunto a \(meal.label)", undo: { delete(entry); save })`, poi dismiss.
  - Il giorno resta quello di default di `FoodEntry.init`, cioè oggi.
- [ ] **Step 5:** `scripts/check.sh`, poi sul simulatore:
  - si modifica una voce, si trascina giù la sheet → la sheet non si chiude, "Annulla" chiede conferma;
  - si sposta una voce a ieri → sparisce da oggi e compare in ieri;
  - si aggiunge da ricerca → toast con Annulla, che rimuove la voce.
- [ ] **Step 6:** Commit: `feat: native sheet behavior, day row and add confirmation toast`.

**Fine Blocco B → `frontend-review`** su Edit, Porzione, Manuale e i campi del Profilo, poi fix.

---

## Blocco C: Aggiungi e scanner

### Task 9: navigation bar e ricerca nativa su Aggiungi

**Files:**
- Modify: `Steak/Views/Add/AddView.swift`: elimina `searchMenu`, `panelDrag`, `togglePanel`, `collapsePanel`, `setPanelProgress`, `SearchPanelAnchors`, `panelProgress`, `panelDragTranslation`, le metriche del pannello e `-uitest-expand-search`.

**Interfaces:**
- Consumes: `AddViewModel.submitSearch()`, `SearchResultRow`.
- Produces: `@State isSearchPresented: Bool`. `-uitest-search=<testo>` imposta il testo, `isSearchPresented = true` e chiama `submitSearch()`.

- [ ] **Step 1:** Struttura.
  - `NavigationStack` con `.navigationTitle("Aggiungi")` large.
  - Camera o stato del permesso come sfondo. Il titolo deve restare leggibile sopra la camera: tieni il gradiente scuro in alto o usa un colore del titolo adatto.
  - Toolbar: torcia (solo con camera autorizzata, stile glass di sistema della toolbar) e "Aggiungi a mano" (`square.and.pencil`, label VoiceOver "Aggiungi alimento a mano").
- [ ] **Step 2:** Ricerca.
  - `.searchable(text: $vm.searchText, isPresented: $isSearchPresented, prompt: "Cerca alimento")` e `.searchToolbarBehavior(.minimize)`.
  - `.onSubmit(of: .search) { vm.submitSearch() }`, `.textInputAutocapitalization(.never)`, `.autocorrectionDisabled()`.
  - Quando `isSearchPresented` è vero, i risultati coprono la camera su sfondo `Theme.paper`.
  - Se la ricerca si chiude, `vm.clearSearch()`.
  - Lo scanner resta attivo solo se `!isSearchPresented`: aggiungi la condizione a `scannerActive`.
- [ ] **Step 3:** Togli i padding magici legati al pannello (B6), per esempio `.padding(.bottom, 140)` negli stati del permesso e `.padding(.bottom, 72)` nella guida. Rimetti `scrollEdgeEffectHidden` qui solo se il bordo sopra la camera lo richiede.
- [ ] **Step 4:** `scripts/check.sh`, poi sul simulatore con `-uitest-tab-add -uitest-search=nutella`: compaiono i risultati; Annulla chiude la ricerca e torna lo scanner; tastiera aperta; AX3.
- [ ] **Step 5:** Commit: `feat: native search and navigation bar on Add tab`.

### Task 10: stati della ricerca e lookup annullabile

**Files:**
- Modify: `Steak/Services/OpenFoodFactsService.swift:194-200`: `search` accetta `onRateLimitWait`
- Modify: `Steak/Views/Add/AddView.swift`: `AddViewModel` e la vista dei risultati

**Interfaces:**
- Produces:
  - `func search(_ term: String, onRateLimitWait: (@Sendable (Int) -> Void)? = nil) async throws -> [OFFProduct]`: chiama la callback prima di ogni attesa del limiter.
  - In `AddViewModel`:
    - `var isWaitingForRateLimit = false`, impostato tramite la callback con un hop sul main actor e azzerato quando parte la richiesta o la ricerca finisce;
    - `var lastSearchedTerm: String?`;
    - `func cancelLookup()`: annulla un `lookupTask` memorizzato e chiama `resumeScanner()`;
    - `private(set) var scanFoundCount = 0`, incrementato solo quando un lookup da scanner trova il prodotto.

- [ ] **Step 1:** Stati nella vista dei risultati.
  - Caricamento: `ProgressView` in cima, anche se ci sono risultati vecchi.
  - In attesa del limiter: "Ancora un attimo…".
  - Vuoto: `ContentUnavailableView.search(text: lastSearchedTerm)`.
  - Errore: `ContentUnavailableView` con icona, messaggio e `Button("Riprova") { vm.submitSearch() }`.
  - `searchError` resta solo per l'errore; il caso vuoto non è più un errore.
- [ ] **Step 2:** Lookup.
  - `handleScannedCode` memorizza `lookupTask`.
  - Mentre `isLookingUpBarcode` è vero, `scannerStatus` mostra "Annulla" → `vm.cancelLookup()`.
  - Un lookup annullato non apre alert né sheet: controlla `Task.isCancelled` prima di assegnare i risultati.
- [ ] **Step 3:** `scripts/check.sh`, poi sul simulatore:
  - due ricerche inviate di seguito → la seconda mostra "Ancora un attimo…", poi i suoi risultati;
  - ricerca senza risultati → `ContentUnavailableView`;
  - modalità aereo → errore con "Riprova".
- [ ] **Step 4:** Commit: `feat: search loading, empty, error and rate-limit states; cancellable lookup`.

### Task 11: permesso fotocamera e scanner

**Files:**
- Modify: `Steak/Views/Add/ScannerView.swift:27` (`isGuidanceEnabled: false`), `:351-366` (`CameraPermission`), `:370-400` (`TorchButton`)
- Modify: `Steak/Views/Add/AddView.swift`: `ensureCameraPermission`, `deniedView`, `.sensoryFeedback`

**Interfaces:**
- Consumes: `AddViewModel.scanFoundCount` (Task 10).
- Produces: nessuna interfaccia nuova.

- [ ] **Step 1:** Permesso (G4).
  - `cameraStatus` si rilegge da `CameraPermission.status` all'apparizione e quando `scenePhase` torna `.active`. Così chi lo attiva in Impostazioni vede subito la camera.
  - `.restricted` ha una vista propria: "Fotocamera bloccata", testo che spiega la restrizione del dispositivo, nessun pulsante Impostazioni.
  - `.denied` resta com'è.
- [ ] **Step 2:** Scanner.
  - `isGuidanceEnabled: false`: resta la nostra `Label`, che porta anche gli stati di lookup ed errore.
  - Sostituisci `.sensoryFeedback(.impact, trigger: vm.isLookingUpBarcode)` con `.sensoryFeedback(.success, trigger: vm.scanFoundCount)`.
  - Torcia: se resta fuori dalla toolbar, `.buttonStyle(.glass)` al posto di `.glassEffect`; in toolbar usa lo stile di sistema.
- [ ] **Step 3:** `scripts/check.sh`, poi sul simulatore: si revoca il permesso in Impostazioni, si torna in app → vista "non disponibile"; si riattiva → la camera riparte senza rilanciare l'app. La parte reale (scan e haptic) è NON VERIFICABILE sul simulatore e va segnalata.
- [ ] **Step 4:** Commit: `fix: live camera permission state, single scanner guidance, success haptic`.

**Fine Blocco C → `frontend-review`** su Aggiungi (camera negata, ricerca, risultati, stati), poi fix.

---

## Blocco D: onboarding, accessibilità trasversale, rifiniture

### Task 12: onboarding a 4 passi

**Files:**
- Modify: `Steak/Views/Onboarding/OnboardingView.swift` (riscrittura dei passi; `StepContainer` resta)
- Modify: `Steak/SteakApp.swift`: `RootView` anima il passaggio a `MainTabView`

**Interfaces:**
- Consumes: `NumericField`, `Units.parseDecimal`, `SectionHeader` (Task 13; nel frattempo usa il titolo di `StepContainer` con il trait `.isHeader`).
- Produces: nessuna interfaccia nuova. `steps = 4`.

- [ ] **Step 1:** Passi.
  - 0 benvenuto.
  - 1 "Su di te":
    - "Nome (facoltativo)" con `.textContentType(.givenName)`;
    - sesso con `optionCard`;
    - età con `Picker` 5…120 (`@State age = 25`, niente `decimalPad`);
    - peso e altezza con `NumericField` (`.decimalPad`) e focus chain nome → peso → altezza.
  - 2 attività + obiettivo.
  - 3 piano.
  - `canAdvance`: il passo 1 richiede solo peso 25..<500 e altezza 80..<260. Il nome vuoto è valido: `finish()` salva una stringa vuota e il Profilo mostra il fallback.
- [ ] **Step 2:** Transizione con direzione.
  - `@State isForward`, il contenuto ha `.id(step)` e `.transition(.asymmetric(insertion: .move(edge: isForward ? .trailing : .leading), removal: .move(edge: isForward ? .leading : .trailing)).combined(with: .opacity))`.
  - Con Riduci movimento: `.opacity`.
  - Elimina la `.transition` morta (riga ~41).
- [ ] **Step 3:** Rifiniture.
  - `.sensoryFeedback(.selection, trigger:)` su sesso, attività e obiettivo.
  - Barra di progresso con `accessibilityLabel("Avanzamento")` e `accessibilityValue("Passo \(step + 1) di 4")`.
  - Raggio della selezione di `optionCard` e `selectRow` uguale a quello della card (concentrico).
  - In `RootView`, `.animation(.smooth, value: profile?.hasCompletedOnboarding)` con transizione `.opacity`.
- [ ] **Step 4:** `scripts/check.sh`, poi sul simulatore senza `-uitest-seed`:
  - avanti e indietro → le direzioni sono corrette;
  - nome vuoto → si prosegue;
  - VoiceOver legge "Passo 2 di 4";
  - fine → transizione morbida al Diario.
- [ ] **Step 5:** Commit: `feat: four-step onboarding with directional transitions`.

### Task 13: accessibilità trasversale, Profilo, tab e stati premuti

**Files:**
- Create: `Steak/Shared/SectionHeader.swift`
- Modify: `Steak/Shared/GlassStyle.swift`: aggiungi `PressableRowStyle`
- Modify: `Steak/Views/Home/CalorieRing.swift:34-37`, `HomeView.swift`, `OnboardingView.swift`, `ProfileView.swift:94-145`, `SteakApp.swift` (`MainTabView`), `AddView.swift` (`SearchResultRow`)

**Interfaces:**
- Produces:
  - `struct SectionHeader: View`, con `init(_ title: String)`: `.font(.steak(.title2, weight: .bold))` e `.accessibilityAddTraits(.isHeader)`.
  - `struct PressableRowStyle: ButtonStyle`: opacità 0.6 quando premuto, animazione `nil` con Riduci movimento.

- [ ] **Step 1:** Titoli e ring.
  - `SectionHeader` su "Macro", sui titoli di `StepContainer` e su ogni titolo di sezione custom. Le `Section("…")` di `Form` sono già header di sistema.
  - `CalorieRing`: `accessibilityValue` = "{rimaste} chilocalorie rimaste, obiettivo {goal}, {pct} percento", oppure "{oltre} chilocalorie in più, obiettivo {goal}, {pct} percento".
- [ ] **Step 2:** Icone e colori secondari.
  - Icone decorative con `.accessibilityHidden(true)`: icone degli header dei pasti, `camera.fill` e `video.slash.fill` negli stati del permesso, chevron delle righe.
  - Sostituisci `.foregroundStyle(.secondary)` e `.tertiary` con `Theme.muted` (`grep -rn "\.secondary\|\.tertiary" Steak`, 20 occorrenze).
  - Contrasto misurato di `Theme.muted`: chiaro 6.9:1 su paper, 7.4:1 su surface, 5.5:1 su blush; scuro 9.0 / 7.8 / 6.7. Tutto ≥ 4.5:1, nessun cambio di colore.
- [ ] **Step 3:** Profilo.
  - Età: `Picker("Età", selection:)` 5…120 con stile `.menu` al posto dello `Stepper` (B4).
  - Riga "Nome": `LabeledContent`, e il tap su tutta la riga mette a fuoco il campo.
- [ ] **Step 4:** Tab e righe.
  - `MainTabView` usa `Tab("Diario", systemImage: "fork.knife", value: AppTab.home) { … }` (B1). `tabBarMinimizeBehavior` è fuori: la spec lo dà come opzionale e sulla tab con la camera non serve.
  - `PressableRowStyle` su `SearchResultRow`, `optionCard`, `selectRow` e su ogni `Button` con `.buttonStyle(.plain)` che avvolge una riga (B7).
- [ ] **Step 5:** Decisione 5. `grep -rn "SteakButtonStyle" Steak` deve mostrare solo azioni primarie: aggiungi nello stato vuoto, aggiungi in Porzione, consenti fotocamera, apri Impostazioni, avanti nell'onboarding. Nessun uso in toolbar o swipe.
- [ ] **Step 6:** `scripts/check.sh`, poi sul simulatore: VoiceOver con navigazione per titoli (rotore) su Home e Onboarding; ring letto per intero; Profilo età con picker; AX3.
- [ ] **Step 7:** Commit: `feat: accessibility pass, Tab API, pressed states, profile age picker`.

**Fine Blocco D → `frontend-review`** su Onboarding, Profilo e il giro completo dell'app, poi fix.

---

## Chiusura

### Task 14: passata copy sulle stringhe nuove

**Files:**
- Modify: i file che contengono le stringhe approvate

- [ ] **Step 1:** Estrai l'elenco delle stringhe nuove o cambiate con `git diff main...HEAD -U0 -- Steak | grep '^+' | grep -o '"[^"]*[a-zà-ù][^"]*"'`, pulito a mano.
  - Toast.
  - Dialog "Scarta modifiche?".
  - Stati della ricerca e della camera bloccata.
  - Sottotitoli dei giorni.
  - Titoli dell'onboarding.
  - Label e hint VoiceOver.
- [ ] **Step 2:** L'orchestratore delega a `copywriting` (Antigravity, ruolo `~/.claude/roles/copywriting.md`) con l'elenco e il contesto: app iOS, tono di Steak, limiti di lunghezza per toast e bottoni. Poi applica le correzioni.
- [ ] **Step 3:** Se cambiano stringhe coperte da `Tests/DiaryChecks.swift` (sottotitoli, `accessibilityDescription`), aggiorna il test. Poi `scripts/check.sh`.
- [ ] **Step 4:** Commit: `copy: polish new user-facing strings`.

### Task 15: verifica finale, documentazione, qa-security, merge

**Files:**
- Modify: `Documentation/UI/Design.md`: nuova sezione "iOS-native pass" con la stessa forma "Verification: … NOT VERIFIED: …" delle precedenti
- Modify: `Documentation/Screenshots/home-light.png`, `home-dark.png`: rifatti dal simulatore, perché il README li mostra

- [ ] **Step 1:** `scripts/check.sh` e `git diff --check main...HEAD`. Expected: tutto verde, nessun whitespace error.
- [ ] **Step 2:** Giro sul simulatore della spec (sezione Verifica): VoiceOver, AX3, Riduci movimento, Riduci trasparenza, chiaro e scuro, tastiera aperta sulla ricerca. Screenshot prima e dopo di Home, Aggiungi, Profilo e Onboarding.
- [ ] **Step 3:** Aggiorna `Design.md` e gli screenshot.
- [ ] **Step 4:** Commit: `docs: record iOS-native pass and refresh screenshots`.
- [ ] **Step 5:** `qa-security` tramite `delegate_task` verso Antigravity (`gemini-4-neon`, reasoning `high`, ruolo `~/.claude/roles/qa-security.md`) su `main...feat/rifinitura-ios`. Punti specifici:
  - `ShareCardImage` non espone dati oltre la card;
  - l'undo non può resuscitare voci dopo "Elimina tutto";
  - nessun log nuovo con dati dell'utente.
  - Segnalazioni CRITICO o ALTO → fix e nuova verifica.
- [ ] **Step 6:** Mostra all'utente il riepilogo del branch e attendi conferma. Poi merge su `main` (`superpowers:finishing-a-development-branch`) e rimozione dei worktree.
