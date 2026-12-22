# Foto al piatto — piano di implementazione

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** l'utente fotografa un piatto (o ne importa uno dal rullino), un modello AI con visione stima ingredienti e valori per 100 g, Steak calcola i totali, li mette subito nel diario come stima provvisoria e chiede una conferma con un tocco, oppure accetta una correzione a parole che aggiorna solo ciò che è sbagliato.

**Architecture:** tutto ciò che è logica pura va in `Steak/Models` e `Steak/Services`, in file solo Foundation/SwiftData, così `scripts/check.sh` lo copre con i check standalone. Questa parte comprende il modello `DishAnalysis`, i totali, la validazione della risposta, il merge della revisione, la costruzione delle richieste, il parsing delle risposte e la macchina a stati della coda. Il motore che parla con il sistema va in `Steak/Photo/`, fuori dai check: `URLSession` in background, `NWPathMonitor`, notifiche, file JPEG. Le schermate vanno in `Steak/Views/Photo/`. Il progetto Xcode usa cartelle sincronizzate, quindi ogni file sotto `Steak/` entra nel target da solo.

**Tech Stack:** SwiftUI, SwiftData, Observation, PhotosUI, UserNotifications, Network, ImageIO, iOS 26.0, Swift 6.0. Nessuna dipendenza nuova. HTTP diretto verso l'API Anthropic (`anthropic-version: 2026-10-21`).

**Spec:** `docs/superpowers/specs/2026-12-13-foto-al-piatto-design.md` (va letta insieme a questo piano).

## Global Constraints

- iOS 26.0, SwiftUI, SwiftData, stringhe in italiano, identità visiva di `Documentation/UI/Design.md`.
- Ogni nuova proprietà su modelli esistenti deve essere opzionale o avere un default, in modo da passare per la migrazione leggera. Va verificato aprendo un database creato dalla versione attuale (`aeb6f88`).
- Nessuna dipendenza nuova. HTTP diretto (`URLSession`) verso `POST https://api.anthropic.com/v1/messages`, header `x-api-key`, `anthropic-version: 2026-10-21`, `content-type: application/json`.
- La chiave API vive nel Keychain, non in `UserDefaults`, in SwiftData o nei log. Non compare mai in `print`, `Logger`, messaggi d'errore o file scritti dall'app.
- L'app deve funzionare senza la capability Time Sensitive, senza crash né errori di firma per chi compila dal repo.
- **I totali li calcola l'app**: `kcal = Σ grammi × kcal_per_100g / 100`, e lo stesso vale per le macro. I totali di `FoodEntry` (`calories`, `protein`, `carbs`, `fat`, `grams`) sono **sempre** la somma degli ingredienti.
- Validazione all'arrivo: grammi e valori per 100 g devono essere numeri finiti ≥ 0, con kcal per 100 g ≤ 900. Il nome non può essere vuoto. **Una risposta non valida è un errore, non un dato.**
- Revisione: gli id restano invariati, cambia solo ciò che la correzione tocca, e i grammi modificati a mano non cambiano salvo che la correzione li citi.
- HTTP in chiaro è permesso **solo** verso indirizzi locali (`NSAllowsLocalNetworking`). Ogni altro URL deve essere HTTPS.
- Errori: 5xx o timeout producono un retry automatico con backoff, al massimo 3 tentativi, poi stato errore con "Riprova".
- Domande: al massimo 3 per giro e al massimo due giri.
- Modelli: predefinito `claude-sonnet-5-5`, alternativa `claude-haiku-5-5`.
- Immagine: JPEG, lato lungo **1568 px**, 200-300 KB. È lo stesso file salvato in Application Support.
- Ogni testo per l'utente viene dal copy deck del Task 1 (`docs/superpowers/specs/2026-12-13-foto-al-piatto-copy.md`). Nessuna stringa inventata nel codice.
- Ogni task termina con `scripts/check.sh` verde.
- Branch `feat/foto-al-piatto`, creato da `design/foto-al-piatto` (che contiene spec e piano), in un worktree `../Steak-foto-al-piatto`. Un solo merge su `main` alla fine, dopo `qa-security` e dopo l'ok dell'utente.

## Review Focus

1. **Risposta del modello malformata, fuori scala, troncata (`max_tokens`) o rifiutata (`refusal`).** L'analisi passa in errore e la voce **conserva** la stima precedente. Una revisione fallita non azzera mai una voce già stimata o confermata. → `Tests/ProviderChecks.swift` (Task 4) e `Tests/AnalysisChecks.swift` (Task 5, transizioni).
2. **La revisione cambia i grammi di un ingrediente modificato a mano, o lo fa sparire, senza che la correzione lo nomini.** L'app ripristina il valore manuale. → `Tests/AnalysisChecks.swift` (Task 3).
3. **Rete assente o app chiusa a metà analisi.** Senza rete l'analisi resta "in coda" e non consuma tentativi. Un'analisi rimasta "in analisi" senza un task vivo al riavvio torna in coda e riparte. → `Tests/AnalysisChecks.swift` (Task 5) e verifica sul simulatore (Task 11).
4. **Voce eliminata mentre l'analisi è in volo, poi "Annulla".** Senza annulla il risultato in arrivo viene scartato, la voce non risorge, e la foto si cancella solo alla scadenza del toast. Con "Annulla" la voce torna e l'analisi riparte. Al riavvio non restano file orfani. → `Tests/ToastChecks.swift` (Task 6) e verifica sul simulatore (Task 11).
5. **Chiave incollata con spazi o a capo, URL `http://example.com`, URL senza schema.** La chiave viene ripulita. Per l'URL compare un messaggio chiaro nelle impostazioni, mai un errore ATS opaco al primo utilizzo. → `Tests/ProviderChecks.swift` (Task 4).

---

## Comandi comuni

- **Check + build:** `scripts/check.sh`. Expected: una riga `… passed` per ogni file in `Tests/`, poi `** BUILD SUCCEEDED **`.
- **Un solo check:** `scripts/check.sh Tests/AnalysisChecks.swift`.
- **Migrazione:** `scripts/migration-check.sh` (Task 2).
- Gli implementer **non** pilotano il simulatore. I passi "sul simulatore" li esegue `frontend-review` nel Task 11, sul device "Steak UI Review" tramite gli strumenti device di T3.
- Stile dei check: `@main struct XChecks { static func main() { precondition(…, "messaggio"); …; print("X checks passed") } }`, come in `Tests/DiaryChecks.swift`.

---

## Task 1: copy deck (copywriting, Antigravity)

Parte in parallelo ai Task 2-7. Serve ai Task 6-10.

**Files:**
- Create: `docs/superpowers/specs/2026-12-13-foto-al-piatto-copy.md`

**Interfaces:**
- Produces: una tabella `chiave | testo | note (dove compare, limite di lunghezza, VoiceOver)`. Chiavi obbligatorie:
  - `chip.fried`, `chip.oilButter`, `chip.sauce`, `chip.half`, `chip.large`. I chip corrispondono a «Fritto», «Con olio/burro», «Con salsa», «Ne ho mangiato metà», «Porzione abbondante». Per ogni chip serve anche la **frase inviata al modello**, per esempio «Il piatto era fritto.».
  - `add.photoButton`, `add.libraryButton`, `context.title`, `context.detailPlaceholder`, `context.analyze`.
  - `entry.analyzingName` (il nome provvisorio della voce), `status.queued`, `status.analyzing`, `status.needsDetail`, `status.toConfirm`, `status.failed`, `status.confirmedA11y` (detto da VoiceOver per l'icona AI).
  - `confirm.kcalLine` con i segnaposto `{kcal}` e `{livello}`, `confidence.high|medium|low`, `confirm.confirm`, `confirm.problem`, `confirm.correctionPlaceholder`, `confirm.sendCorrection`, `confirm.save`, `toast.confirmed`.
  - `questions.title`, `questions.freeTextPlaceholder`, `questions.send`.
  - `home.cardTitle` («Piatti da completare»), `home.cardRowA11y`.
  - `notif.toConfirm.title|body` («Piatto analizzato: conferma»), `notif.needsDetail.title|body`.
  - `error.invalidKey`, `error.rateLimited`, `error.billing`, `error.server`, `error.timeout`, `error.offline`, `error.localNetworkDenied`, `error.refused`, `error.truncated`, `error.notFood` (con il segnaposto `{motivo}`), `error.invalidResponse`, `error.notConfigured`, `error.retry`, `error.openSettings`.
  - `settings.title` («Analisi foto»), `settings.provider.anthropic`, `settings.provider.openAI`, `settings.model.sonnet`, `settings.model.haiku`, `settings.key.placeholder`, `settings.key.saved`, `settings.key.replace`, `settings.key.remove`, `settings.baseURL`, `settings.customModel`, `settings.keyOptional`, `settings.insecureURL`, `settings.footer.privacy`, `settings.notConfigured.explain`.
  - `infoplist.camera` (fotocamera per i codici a barre **e** per le foto dei piatti), `infoplist.localNetwork`.

- [ ] **Step 1:** Delega a `copywriting` su Antigravity (`antigravity` / `gemini-4-neon` / `thought_level: medium`, con il ruolo `~/.claude/roles/copywriting.md`). Il brief contiene le sezioni "Flusso utente", "Impostazioni", "Rete, background e affidabilità" e "Privacy" della spec, la lista di chiavi qui sopra e questi vincoli: italiano, tono di Steak (diretto, niente punti esclamativi), errori che dicono cosa fare. Le stringhe in UI devono restare leggibili a Dynamic Type AX3.
- [ ] **Step 2:** Controlla che tutte le chiavi siano presenti, poi fai il commit `docs: add copy deck for photo analysis`.

---

## Task 2: modello dati e migrazione

**Files:**
- Create: `Steak/Models/DishAnalysis.swift`, `Tests/AnalysisChecks.swift`, `scripts/migration-check.sh`, `Tests/Migration/Seed.swift`, `Tests/Migration/Verify.swift`
- Modify: `Steak/Models/FoodEntry.swift`, `Steak/Models/FoodEntrySnapshot.swift`, `Steak/SteakApp.swift` (container), `Steak/Views/Add/PortionPickerSheet.swift`, `Steak/Views/Add/ManualFoodForm.swift`, `Steak/Views/Add/AddView.swift` (passa l'origine)

**Interfaces:**
- Produces, in `Steak/Models/DishAnalysis.swift`:
  - `enum FoodEntryOrigin: String, Codable, Sendable { case manual, barcode, search, photoAI }`
  - `enum AnalysisStatus: String, Codable, Sendable { case queued, analyzing, needsDetail, toConfirm, confirmed, failed }`
  - `enum AnalysisConfidence: String, Codable, Sendable { case high, medium, low }`
  - `struct AnalysisIngredient: Codable, Equatable, Identifiable, Sendable { var id: String; var name: String; var state: String; var grams: Double; var kcalPer100g: Double; var proteinPer100g: Double; var carbsPer100g: Double; var fatPer100g: Double; var isManual: Bool }`
  - `struct AnalysisQuestion: Codable, Equatable, Identifiable, Sendable { var id: String; var text: String; var suggestions: [String] }`
  - `struct NutritionTotals: Equatable, Sendable { var kcal, protein, carbs, fat, grams: Double }` e `extension Array where Element == AnalysisIngredient { var totals: NutritionTotals }`
  - `@Model final class DishAnalysis`, con i campi:
    - `@Attribute(.unique) var id: UUID`, `var photoFilename: String`, `var statusRaw: String`;
    - `var confidenceRaw: String?`, `var confidenceReason: String?`;
    - `var userDetail: String`, `var chipKeys: [String]` (chiavi `chip.*` del copy deck);
    - `var ingredientsData: Data`, `var questionsData: Data` (JSON, vedi Ruling sotto);
    - `var questionRounds: Int`, `var pendingCorrection: String?` (nil vuol dire prima analisi), `var attempts: Int`;
    - `var providerRaw: String?`, `var modelName: String?`, `var lastErrorCode: String?`;
    - `var entry: FoodEntry?`.
    - Accessori calcolati: `status`, `confidence`, `ingredients` e `questions`, in lettura e scrittura, che codificano e decodificano JSON.
  - `FoodEntry`: `var originRaw: String?`, `@Relationship(deleteRule: .cascade, inverse: \DishAnalysis.entry) var analysis: DishAnalysis?`, `var origin: FoodEntryOrigin?` calcolato, e `func applyTotals(_ t: NutritionTotals)`, che scrive `calories`, `protein`, `carbs`, `fat` e `grams`.
  - `FoodEntrySnapshot`: aggiunge `origin: FoodEntryOrigin?` e `analysis: DishAnalysisSnapshot?`, una struct con **tutti** i campi memorizzati di `DishAnalysis`. `makeEntry()` ricrea anche l'analisi collegata.
  - `SteakApp`: `ModelContainer(for: UserProfile.self, FoodEntry.self, DishAnalysis.self)`, esposto come `static let shared` in un `enum SteakStore` dentro `SteakApp.swift`, così il motore del Task 7 usa lo stesso container. Il `fatalError` resta.
- **Ruling:** ingredienti e domande vengono salvati come `Data` JSON e non come array Codable di SwiftData. Motivo: i tipi composti con enum annidati in SwiftData sono fragili. Costo se sbagliato: non si possono fare query sugli ingredienti, che non servono.
- **Ruling:** le voci create da `PortionPickerSheet` ricevono `.barcode` se il prodotto viene dallo scanner e `.search` se viene dalla ricerca. Per passarla si aggiunge `var selectedOrigin: FoodEntryOrigin` in `AddViewModel`, impostato dove oggi si imposta `selectedProduct`. `ManualFoodForm` usa `.manual`.

- [ ] **Step 1: scrivi il check che fallisce** in `Tests/AnalysisChecks.swift`:

```swift
let pasta = AnalysisIngredient(id: "i1", name: "Pasta", state: "cotta", grams: 200, kcalPer100g: 150, proteinPer100g: 5, carbsPer100g: 30, fatPer100g: 1, isManual: false)
let olio = AnalysisIngredient(id: "i2", name: "Olio", state: "crudo", grams: 10, kcalPer100g: 884, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 100, isManual: false)
let t = [pasta, olio].totals
precondition(abs(t.kcal - 388.4) < 0.001 && abs(t.fat - 12) < 0.001 && t.grams == 210 && abs(t.carbs - 60) < 0.001)
precondition([AnalysisIngredient]().totals == NutritionTotals(kcal: 0, protein: 0, carbs: 0, fat: 0, grams: 0))
// snapshot: ogni campo di DishAnalysis sopravvive a snapshot → makeEntry, anche ingredienti, domande e stato
```

Il check del round trip dello snapshot usa un `ModelContainer` in memoria con i tre modelli, come i check SwiftData esistenti, se ce ne sono. In caso contrario usa `ModelConfiguration(isStoredInMemoryOnly: true)`.

- [ ] **Step 2:** `scripts/check.sh Tests/AnalysisChecks.swift`. Expected: errore di compilazione, perché `AnalysisIngredient` non esiste ancora.
- [ ] **Step 3:** implementa le interfacce elencate sopra e passa l'origine nei tre punti di creazione (`grep -rn 'FoodEntry(' Steak`). Il seed di test in `SteakApp` resta senza origine.
- [ ] **Step 4:** scrivi `scripts/migration-check.sh`:
  1. Estrae con `git show aeb6f88:<path>` i file `Steak/Models/*.swift` di `main` in una cartella temporanea.
  2. Li compila con `Tests/Migration/Seed.swift`, che crea uno store SQLite in un percorso passato come argomento con un `UserProfile` e 3 `FoodEntry`.
  3. Compila i `Steak/Models/*.swift` correnti con `Tests/Migration/Verify.swift`, che apre lo stesso store con i tre modelli e verifica che ci siano 3 voci con nomi e kcal invariati, `originRaw == nil` e `analysis == nil`.
  4. Stampa `Migration check passed`.

  `Tests/Migration/` è una sottocartella: `check.sh` non la vede, perché legge solo `Tests/*.swift`.
- [ ] **Step 5:** esegui `scripts/check.sh` e `scripts/migration-check.sh`. Expected: tutti i check passano, compreso `Migration check passed`, e `** BUILD SUCCEEDED **`.
- [ ] **Step 6:** commit `feat: add dish analysis model with migration check`.

---

## Task 3: schema della risposta, validazione e merge della revisione

**Files:**
- Create: `Steak/Services/AnalysisPayload.swift`, `Steak/Services/RevisionMerge.swift`
- Modify: `Tests/AnalysisChecks.swift`

**Interfaces:**
- Consumes: i tipi del Task 2.
- Produces:
  - `struct AnalysisPayload: Codable, Equatable`. Chiavi JSON snake_case: `is_food`, `not_food_reason`, `dish_name`, `confidence`, `confidence_reason`, `ingredients[]` (`id`, `name`, `state`, `grams`, `kcal_per_100g`, `protein_per_100g`, `carbs_per_100g`, `fat_per_100g`), `questions[]` (`id`, `text`, `suggestions[]`). Tutti i campi sono obbligatori. Una stringa vuota significa "nessuno", quindi non ci sono `null`.
  - `static let jsonSchema: [String: Any]`: lo schema dei campi qui sopra, con `additionalProperties: false` e `required` su ogni oggetto. Non contiene `minimum` o `maximum`, perché i limiti li controlla l'app. `confidence` è un `enum` con `high`, `medium` e `low`.
  - `static func decodeValidated(_ data: Data) throws(AnalysisValidationError) -> AnalysisPayload`
  - `enum AnalysisValidationError: Error, Equatable { case malformed, notFood(String), emptyDishName, noIngredients, invalidIngredient(id: String), duplicateID(String), tooManyQuestions }`
  - `static func extractJSONObject(from text: String) -> Data?`: toglie i recinti ```` ``` ```` e prende dal primo `{` all'ultima `}`.
  - `var storedIngredients: [AnalysisIngredient]`, con `isManual: false`.
  - `enum RevisionMerge { static func apply(revised: [AnalysisIngredient], current: [AnalysisIngredient], correction: String) -> [AnalysisIngredient] }`
- Limiti di validazione:
  - Ogni numero deve essere finito e ≥ 0.
  - `grams ≤ 3000`, `kcal_per_100g ≤ 900`, ogni macro per 100 g ≤ 100.
  - `dish_name` e i nomi degli ingredienti, una volta tolti gli spazi, non possono essere vuoti. Gli id non possono essere vuoti e devono essere unici.
  - Se `is_food` è vero, serve almeno un ingrediente. Se è falso, l'errore è `notFood(not_food_reason)`, a prescindere dagli altri campi.
  - Più di 3 domande producono `tooManyQuestions`. I suggerimenti oltre il quarto vengono **troncati**: è un dettaglio cosmetico, non un errore.
- Regole di `RevisionMerge.apply`, nell'ordine:
  1. Il risultato parte da `revised`.
  2. Un ingrediente `current` con `isManual` e lo stesso id in `revised` riprende i grammi manuali e resta `isManual: true`, **a meno che** `correction` non contenga il suo nome. Il confronto ignora maiuscole e accenti (`range(of:options:[.caseInsensitive,.diacriticInsensitive])`). Se il nome è citato, si accettano i grammi del modello e `isManual` diventa `false`.
  3. Un ingrediente `current` con `isManual` che manca in `revised` e non è citato nella correzione viene riaggiunto in coda, invariato.
  4. Un ingrediente non manuale che manca viene accettato come rimosso.
  5. I nuovi id vengono accettati.
- **Ruling:** solo gli ingredienti manuali spariti vengono ripristinati. Motivo: una correzione come «c'era solo riso» rimuove legittimamente ingredienti che non nomina. Costo se sbagliato: un ingrediente non manuale perso per errore. L'utente lo vede comunque nella conferma e può chiedere una correzione.

- [ ] **Step 1: scrivi i check che falliscono**, in `Tests/AnalysisChecks.swift`, usando un JSON valido costruito nel test:
  - La risposta valida viene decodificata, e `storedIngredients.totals` dà le kcal attese.
  - `kcal_per_100g: 901` → `invalidIngredient(id:)`. `grams: -1` → `invalidIngredient`. `grams: 3001` → `invalidIngredient`.
  - Un numero come stringa (`"grams": "200"`) o un JSON troncato → `malformed`.
  - `dish_name: "  "` → `emptyDishName`. Un id duplicato → `duplicateID("i1")`. Quattro domande → `tooManyQuestions`.
  - `is_food: false, not_food_reason: "È un gatto"` → `notFood("È un gatto")`. Sei suggerimenti → ne restano 4.
  - `extractJSONObject("Ecco:\n```json\n{\"a\":1}\n```")` restituisce dei `Data` che si decodificano in `{"a":1}`. `extractJSONObject("niente")` restituisce `nil`.
  - Merge (Review Focus 2):
    - Manuale `i1` a 150 g, il modello lo rimanda a 250 g, la correzione è «era pollo» → resta 150 g con `isManual`.
    - Stesso caso con la correzione «la pasta era 250 grammi» e il nome `Pasta` → 250 g, `isManual: false`.
    - Il manuale `i1` sparisce dal revised → viene riaggiunto.
    - Il non manuale `i2` sparisce → resta rimosso.
    - Un nuovo `i3` → è presente.
- [ ] **Step 2:** `scripts/check.sh Tests/AnalysisChecks.swift`. Expected: errore di compilazione, perché `AnalysisPayload` non esiste.
- [ ] **Step 3:** implementa le interfacce.
- [ ] **Step 4:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 5:** commit `feat: validate analysis responses and merge revisions`.

---

## Task 4: provider, chiave, richieste e parsing

**Files:**
- Create: `Steak/Services/AIProviderSettings.swift`, `Steak/Services/KeychainStore.swift`, `Steak/Services/AnalysisPrompt.swift`, `Steak/Services/AnalysisRequestBuilder.swift`, `Steak/Services/AnalysisResponseParser.swift`, `Tests/ProviderChecks.swift`

**Interfaces:**
- Consumes: `AnalysisPayload` (Task 3).
- Produces:
  - Tipi base:
    - `enum AIProviderKind: String, CaseIterable, Sendable { case anthropic, openAICompatible }`
    - `enum AnthropicModel: String, CaseIterable, Sendable { case sonnet = "claude-sonnet-5-5", haiku = "claude-haiku-5-5" }`
  - `struct AIProviderSettings: Equatable, Sendable`:
    - campi: `var kind`, `var anthropicModel`, `var baseURL: String`, `var customModel: String`;
    - `static func load(from: UserDefaults) -> Self` e `func save(to: UserDefaults)`, con le chiavi `photoAI.provider`, `photoAI.anthropicModel`, `photoAI.baseURL`, `photoAI.customModel`. Il default è Anthropic con Sonnet;
    - `var modelName: String`;
    - `var keychainAccount: String`, uguale a `kind.rawValue`;
    - `func issue(hasKey: Bool) -> AIProviderSettingsIssue?`.
  - `enum AIProviderSettingsIssue: Equatable { case missingKey, missingBaseURL, invalidBaseURL, insecureRemoteURL, missingModel }`.
    - Per Anthropic la chiave è obbligatoria.
    - Per il provider compatibile la chiave è facoltativa. L'URL deve avere schema `http` o `https` e un host. `http` è ammesso solo se `LocalNetworkHost.isLocal(host)`.
  - `enum LocalNetworkHost { static func isLocal(_ host: String) -> Bool }`. Sono locali:
    - IPv4 `10/8`, `172.16/12`, `192.168/16`, `127/8`, `169.254/16`;
    - IPv6 `::1`, `fe80::/10`, `fc00::/7`;
    - nomi che finiscono con `.local`;
    - nomi senza punti, come `localhost` o `mac-mini`.
  - `struct KeychainStore { let service: String; func read(account: String) -> String?; func save(_ value: String, account: String) throws; func delete(account: String) }`:
    - usa `kSecClassGenericPassword` con `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, perché il motore deve leggere la chiave anche a schermo bloccato quando riprende la coda;
    - il service è `com.fra.steak.photoAI`;
    - `save` toglie spazi e a capo prima di salvare.
  - `enum AnalysisPrompt { static func system(allowQuestions: Bool) -> String; static func userText(context: String) -> String; static func revisionText(currentJSON: String, correction: String, manualIDs: [String]) -> String }`. Il testo lo scrive l'implementer, ma deve contenere queste regole:
    - risposta in JSON conforme allo schema, nomi in italiano, un solo piatto (se ce ne sono più, analizzare il principale);
    - ogni ingrediente visibile o tipico della ricetta, con **grassi di cottura (olio, burro) e salse come ingredienti separati**;
    - grammi e valori per 100 g nello **stesso stato** in cui il cibo è nel piatto (cotto se è cotto);
    - porzione stimata da riferimenti visivi (un piatto piano misura circa 26 cm, le posate) e **niente arrotondamenti per difetto**, perché i modelli sottostimano soprattutto le porzioni grandi;
    - il contesto dell'utente vale come un fatto;
    - `confidence_reason` breve e in italiano se l'affidabilità non è `high`;
    - da 0 a 3 domande, solo se la risposta cambierebbe le kcal totali di circa il 15% o più, con 2-4 risposte suggerite brevi. Quando `allowQuestions` è falso, le domande devono essere `[]`;
    - `is_food: false` con il motivo se la foto non mostra cibo;
    - id brevi e stabili (`i1`, `i2`, …);
    - in revisione: gli id restano invariati, cambia solo ciò che la correzione tocca, e i grammi degli id manuali non cambiano salvo che la correzione li citi.
  - `struct AnalysisInput: Sendable { let jpeg: Data; let context: String; let revision: Revision?; struct Revision: Sendable { let currentJSON: String; let correction: String; let manualIDs: [String] }; let allowQuestions: Bool }`
  - `enum AnalysisRequestBuilder { static func make(settings: AIProviderSettings, apiKey: String?, input: AnalysisInput) throws(AnalysisError) -> (request: URLRequest, body: Data) }`. Il body viene restituito a parte: il Task 7 lo scrive su file per l'upload in background. `request.httpBody` resta `nil`.
    - **Anthropic:** `POST https://api.anthropic.com/v1/messages` con gli header `x-api-key`, `anthropic-version: 2026-10-21` e `content-type: application/json`. Body:
      - `model`, `max_tokens: 16000`, `system`;
      - `output_config: {effort: "medium", format: {type: "json_schema", schema: AnalysisPayload.jsonSchema}}`;
      - `messages: [{role: "user", content: [{type: "image", source: {type: "base64", media_type: "image/jpeg", data}}, {type: "text", text}]}]`;
      - niente `temperature` e niente `thinking`.
    - **Compatibile OpenAI:** `POST {baseURL senza / finale}/chat/completions`, con `authorization: Bearer <key>` solo se la chiave non è vuota. Body:
      - `model`;
      - `messages: [{role: "system", content}, {role: "user", content: [{type: "text", text}, {type: "image_url", image_url: {url: "data:image/jpeg;base64,…"}}]}]`;
      - `response_format: {type: "json_schema", json_schema: {name: "dish_analysis", strict: true, schema}}`.
    - `timeoutInterval` è 120 s. Se `settings.issue(hasKey:)` non è nil il builder lancia `.notConfigured`.
  - `enum AnalysisResponseParser { static func payload(kind: AIProviderKind, statusCode: Int, body: Data) throws(AnalysisError) -> AnalysisPayload }`. Mappatura:
    - 401 e 403 → `invalidKey`;
    - 429 → `rateLimited`;
    - 402, oppure 400 con un messaggio che contiene `credit balance` → `billing`;
    - 408 → `timeout`;
    - 500…599 e 529 → `server`;
    - altri status diversi da 200 → `invalidResponse`;
    - per Anthropic con 200: `stop_reason == "refusal"` → `refused`, `"max_tokens"` → `truncated`. Altrimenti si prende il **primo blocco `type == "text"`**, saltando i blocchi `thinking`;
    - per OpenAI con 200: `choices[0].message.content`, passato a `extractJSONObject`;
    - poi `decodeValidated`. `notFood(r)` diventa `AnalysisError.notFood(r)`, e ogni altro errore di validazione diventa `invalidResponse`.
  - `enum AnalysisError: Error, Equatable, Sendable { case invalidKey, rateLimited, billing, server, timeout, offline, localNetworkDenied, refused, truncated, notFood(String), invalidResponse, notConfigured }`, con:
    - `var isRetryable: Bool`, vero per `server` e `timeout`;
    - `var opensSettings: Bool`, vero per `invalidKey`, `notConfigured`, `localNetworkDenied`;
    - `var code: String` e `init?(code: String)` per salvarlo in `lastErrorCode`. Per `notFood` il formato è `notFood:<motivo>`.
- **Ruling:** con il provider compatibile `response_format` viene sempre inviato, senza un secondo tentativo senza di esso. Motivo: Ollama, LM Studio e vLLM lo supportano, e `extractJSONObject` copre i server che lo ignorano. Costo se sbagliato: un server che lo rifiuta con un 400 non è utilizzabile. Va scritto nel README (Task 12).

- [ ] **Step 1: scrivi i check che falliscono**, in `Tests/ProviderChecks.swift`:
  - Il builder Anthropic produce URL e header esatti. Il body (letto con `JSONSerialization`) contiene `model == "claude-sonnet-5-5"`, `output_config.format.type == "json_schema"`, il primo blocco di `content` con `source.media_type == "image/jpeg"` e nessuna chiave `temperature`.
  - Il builder Anthropic senza chiave → `.notConfigured`.
  - Builder OpenAI con base `http://192.168.1.20:11434/v1/`:
    - l'URL è `http://192.168.1.20:11434/v1/chat/completions` e non c'è nessun header `authorization` se la chiave è vuota;
    - con la chiave `"sk-x"` l'header è `Bearer sk-x`;
    - l'immagine comincia con `data:image/jpeg;base64,`.
  - Il parser, con body costruiti nel test:
    - un 200 con un blocco `thinking` e poi un `text` valido → payload;
    - `stop_reason: "refusal"` → `refused`; `"max_tokens"` → `truncated`;
    - 401 → `invalidKey`; 429 → `rateLimited`; 529 → `server`; 400 con `credit balance` → `billing`;
    - un 200 con testo non JSON → `invalidResponse`;
    - OpenAI con il contenuto dentro ```` ```json ```` → payload.
  - Impostazioni (Review Focus 5):
    - `http://example.com/v1` → `insecureRemoteURL`;
    - `example.com` senza schema → `invalidBaseURL`;
    - `http://mac-mini:1234` → nessun problema;
    - `https://api.example.com/v1` con `customModel` vuoto → `missingModel`;
    - Anthropic senza chiave → `missingKey`.
  - `LocalNetworkHost`: `10.0.0.5`, `172.20.1.1`, `fe80::1`, `nas.local` e `localhost` → locali. `172.32.0.1`, `8.8.8.8` e `example.com` → non locali.
  - Round trip del codice d'errore: `AnalysisError(code: AnalysisError.notFood("È un gatto").code) == .notFood("È un gatto")`.
  - Nessun check per il Keychain, perché dal binario macOS potrebbe chiedere un permesso. Lo verificano il simulatore (Task 11) e `qa-security`.
- [ ] **Step 2:** `scripts/check.sh Tests/ProviderChecks.swift`. Expected: errore di compilazione.
- [ ] **Step 3:** implementa le interfacce.
- [ ] **Step 4:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 5:** commit `feat: add photo analysis providers, settings and keychain store`.

---

## Task 5: macchina a stati della coda

**Files:**
- Create: `Steak/Services/AnalysisStateMachine.swift`
- Modify: `Tests/AnalysisChecks.swift`

**Interfaces:**
- Consumes: `AnalysisStatus` (Task 2), `AnalysisError` (Task 4).
- Produces:
  - `struct AnalysisProgress: Equatable, Sendable { var status: AnalysisStatus; var attempts: Int; var questionRounds: Int; var lastErrorCode: String? }`
  - `enum AnalysisStateMachine`:
    - `static let maxAttempts = 3`
    - `static func afterSuccess(_ p: AnalysisProgress, questionCount: Int) -> AnalysisProgress`
    - `static func afterFailure(_ p: AnalysisProgress, error: AnalysisError) -> (progress: AnalysisProgress, retryAfter: TimeInterval?)`
    - `static func allowsQuestions(_ p: AnalysisProgress) -> Bool`, vero se `questionRounds < 2`
    - `static func recoverOnLaunch(_ p: AnalysisProgress, hasLiveTask: Bool) -> AnalysisProgress`
- Regole:
  - **Successo:** se ci sono domande e `questionRounds < 2`, lo stato diventa `needsDetail` e i round aumentano di 1. Altrimenti diventa `toConfirm`, e le domande si scartano a valle. `attempts` torna a 0 e `lastErrorCode` a nil.
  - **Fallimento con `offline`:** lo stato è `queued`, `attempts` resta invariato e `retryAfter` è nil, perché si riparte con la rete.
  - **Fallimento ritentabile:** `attempts` aumenta di 1. Se resta sotto `maxAttempts`, lo stato è `queued` con `retryAfter` di 2 s dopo il primo tentativo e 10 s dopo il secondo. Al terzo lo stato è `failed`.
  - **Ogni altro errore:** lo stato è `failed` e si salva `lastErrorCode`.
  - **Al riavvio:** un'analisi `analyzing` senza task vivo torna `queued`. Gli altri stati restano invariati.
  - La macchina non tocca mai i valori della voce. Su `failed` il motore (Task 7) **non** modifica `FoodEntry` (Review Focus 1).

- [ ] **Step 1: scrivi i check che falliscono**, uno per regola (Review Focus 1 e 3):
  - `server` con 0 tentativi → `queued`, 1 tentativo, `retryAfter == 2`.
  - `server` con 2 tentativi → `failed`, 3 tentativi, `retryAfter == nil`.
  - `offline` con 1 tentativo → `queued`, 1 tentativo.
  - `invalidKey` → `failed` con `lastErrorCode == "invalidKey"`.
  - Successo con 2 domande e 0 round → `needsDetail`, 1 round. Successo con 2 domande e 2 round → `toConfirm`.
  - `recoverOnLaunch(analyzing, hasLiveTask: false)` → `queued`. `recoverOnLaunch(analyzing, hasLiveTask: true)` → `analyzing`.
- [ ] **Step 2:** `scripts/check.sh Tests/AnalysisChecks.swift`. Expected: errore di compilazione.
- [ ] **Step 3:** implementa `AnalysisStateMachine`.
- [ ] **Step 4:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 5:** commit `feat: add analysis queue state machine`.

---

## Task 6: file delle foto, data di scatto e ciclo di vita dell'eliminazione

**Files:**
- Create: `Steak/Photo/DishPhotoStore.swift`, `Steak/Services/PhotoDate.swift`
- Modify: `Steak/Services/ToastCenter.swift`, `Steak/Views/Add/ToastCenter+Added.swift`, `Steak/Views/Home/HomeView.swift` (`delete`), `Steak/Views/Profile/ProfileView.swift` (`wipeEntries`, `resetAll`), `Tests/ToastChecks.swift`, `Tests/AnalysisChecks.swift`

**Interfaces:**
- Consumes: `FoodEntrySnapshot` con l'analisi (Task 2).
- Produces:
  - `ToastCenter.show(_:style:undo:duration:onExpire:)`, con un nuovo parametro `onExpire: (() -> Void)? = nil`. Viene chiamato **una volta** quando il toast scade, quando viene chiuso o quando un nuovo toast lo sostituisce. Non viene chiamato se si esegue l'annulla.
  - `enum PhotoDate { static func parse(exifDateTimeOriginal: String, offset: String?) -> Date? }`. Il formato è `yyyy:MM:dd HH:mm:ss` con `en_US_POSIX`. L'offset ha la forma `+01:00`. Senza offset si usa il fuso corrente.
  - `enum DishPhotoStore` in `Steak/Photo/`, quindi con UIKit:
    - `static func prepareJPEG(from image: UIImage) -> Data?`: lato lungo 1568 px (senza ingrandire), qualità che parte da 0,8 e scende a passi di 0,1 fino a 0,4 finché il file supera 300 KB;
    - `static func shootingDate(of data: Data) -> Date?`, che legge con ImageIO `DateTimeOriginal` e `OffsetTimeOriginal` dall'EXIF e usa `PhotoDate.parse`;
    - `static func save(_ jpeg: Data, id: UUID) throws -> String`, che restituisce il nome del file;
    - `static func url(for filename: String) -> URL`;
    - `static func delete(_ filename: String)`;
    - `static func removeOrphans(keeping: Set<String>)`.

    I file stanno in `Application Support/DishPhotos/`, con protezione `.completeUntilFirstUserAuthentication`, così il motore li legge quando l'app viene risvegliata a schermo bloccato.
- Comportamento dell'eliminazione:
  - `HomeView.delete(entry)`:
    1. Prende lo snapshot (che contiene l'analisi) ed elimina la voce. L'analisi va via in cascata.
    2. Chiama `AnalysisEngine.shared.cancel(analysisID:)`, che nel Task 7 è un no-op se non c'è niente in volo.
    3. Mostra il toast con `onExpire: { DishPhotoStore.delete(filename) }`.
    4. Se si esegue l'annulla, reinserisce voce e analisi. Se l'analisi era `queued` o `analyzing`, la rimette `queued` e chiama `AnalysisEngine.shared.pump()`.
  - Fino al Task 7 le due chiamate al motore restano commentate come `// Task 7`. Il Task 7 le attiva.
  - `wipeEntries` e `resetAll`, dopo un salvataggio riuscito, cancellano tutta la cartella `DishPhotos`.
  - `grep -rn 'context.delete\|modelContext.delete' Steak` deve risultare coperto. `ToastCenter+Added.swift` elimina voci appena aggiunte, che non hanno foto: lì non serve niente.

- [ ] **Step 1: scrivi i check che falliscono:**
  - In `Tests/ToastChecks.swift`:
    - `onExpire` scatta dopo la durata;
    - scatta quando un secondo toast sostituisce il primo, e una volta sola;
    - non scatta dopo `undo()`;
    - non scatta due volte se dopo la scadenza si chiama `dismiss`.

    Si usa una durata breve con il pattern di attesa già presente nel file.
  - In `Tests/AnalysisChecks.swift`:
    - `PhotoDate.parse(exifDateTimeOriginal: "2026:12:13 13:05:00", offset: "+01:00")` restituisce `2026-12-13T12:05:00Z`;
    - una stringa malformata restituisce `nil`.
- [ ] **Step 2:** `scripts/check.sh`. Expected: fallisce sui nuovi check.
- [ ] **Step 3:** implementa `onExpire`, `PhotoDate`, `DishPhotoStore` e il nuovo flusso di eliminazione.
- [ ] **Step 4:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 5:** commit `feat: store dish photos and delete them when undo expires`.

---

## Task 7: motore di analisi (coda, background, rete, notifiche)

**Files:**
- Create: `Steak/Photo/AnalysisEngine.swift`, `Steak/Photo/AnalysisNotifications.swift`, `Steak/Photo/AnalysisError+Copy.swift`
- Modify: `Steak/SteakApp.swift`, `Steak/Views/Home/HomeView.swift` (attiva le chiamate `// Task 7`)

**Interfaces:**
- Consumes: Task 2-6 e il copy deck (Task 1).
- Produces:
  - `enum PhotoRoute: Identifiable, Hashable { case review(UUID) }`, dove l'id è quello dell'analisi. La stessa sheet mostra le domande se lo stato è `needsDetail`, altrimenti la conferma o l'errore (Task 9).
  - `@MainActor @Observable final class AnalysisEngine`. I membri sono:
    - `static let shared`, `static let sessionIdentifier = "com.fra.steak.photo-analysis"`;
    - `var route: PhotoRoute?`;
    - `func start()`, chiamato una volta all'avvio;
    - `func submit(_ analysis: DishAnalysis)`;
    - `func requestRevision(_ analysis: DishAnalysis, correction: String)`;
    - `func retry(_ analysis: DishAnalysis)`;
    - `func cancel(analysisID: UUID)`;
    - `func pump()`;
    - `func handleBackgroundEvents() async`.
  - `extension AnalysisError { var userMessage: String }`, con i testi `error.*` del copy deck.
  - `enum AnalysisNotifications { static func requestAuthorizationIfNeeded() async; static func post(for analysis: DishAnalysis, dishName: String); static func remove(analysisID: UUID) }` e un `NotificationRouter: NSObject, UNUserNotificationCenterDelegate`. Su `didReceive` il router imposta `AnalysisEngine.shared.route = .review(id)`, con l'id preso da `userInfo["analysisID"]`.
- Comportamento:
  - **Sessione:** `URLSessionConfiguration.background(withIdentifier:)` con `sessionSendsLaunchEvents = true` e `isDiscretionary = false`. Il delegate è un oggetto `nonisolated` che accumula i `Data` per task e passa il risultato all'engine sul `MainActor`. `taskDescription` contiene l'UUID dell'analisi.
  - **`pump()`:** per ogni analisi `queued`, con la rete `satisfied` e `settings.issue(hasKey:) == nil`:
    1. Legge la foto da `DishPhotoStore`.
    2. Costruisce `AnalysisInput`. Il contesto è formato dalle frasi dei chip più `userDetail`. Se `pendingCorrection != nil` è una revisione, con `currentJSON` uguale agli ingredienti correnti codificati e `manualIDs`. `allowQuestions` viene da `AnalysisStateMachine.allowsQuestions`.
    3. Scrive il body in `Caches/AnalysisUploads/<id>.json`, con la stessa protezione file delle foto.
    4. Avvia `uploadTask(with:fromFile:)`, porta lo stato ad `analyzing` e salva `providerRaw` e `modelName`.
    5. Le analisi partono tutte in parallelo.
    6. Se la configurazione manca, l'analisi va in `failed` con `notConfigured`.
  - **Al completamento:**
    1. Cancella il file del body.
    2. Cerca l'analisi per id. **Se non esiste più, scarta il risultato** (Review Focus 4).
    3. Su successo il payload passa da `RevisionMerge.apply` se era una revisione. Poi si impostano `ingredients`, `confidence`, `confidenceReason` e le domande (che sono `[]` se si va in `toConfirm`). Sulla voce si impostano `entry.name = dish_name` e `entry.applyTotals(...)`. Infine `pendingCorrection = nil` e lo stato arriva da `afterSuccess`.
    4. Su errore si applica `afterFailure`. Se c'è `retryAfter`, si attende con `Task.sleep` e poi si chiama `pump()`.
    5. `URLError.notConnectedToInternet` diventa `offline`. Se il provider è locale e la rete risulta `satisfied`, diventa `localNetworkDenied`. `URLError.timedOut` diventa `timeout`.
  - **Notifiche:**
    - Un risultato `toConfirm` o `needsDetail` con l'app non attiva produce `post`. `needsDetail` usa `interruptionLevel = .timeSensitive`: senza la capability, il sistema la consegna come notifica attiva, senza errori.
    - Con l'app attiva si imposta `route = .review(id)` **solo se** `route == nil`. Le altre voci restano "da confermare" nel diario.
    - La conferma o l'eliminazione chiamano `remove`.
  - **`start()`:**
    1. Ricrea la sessione e chiede a `getAllTasks` gli id ancora vivi.
    2. Applica `recoverOnLaunch` a ogni analisi `analyzing`.
    3. Esegue `DishPhotoStore.removeOrphans(keeping:)` con i `photoFilename` delle analisi esistenti.
    4. Avvia `NWPathMonitor`: quando lo stato passa a `satisfied` chiama `pump()`.
    5. Imposta il delegate delle notifiche.
  - **`SteakApp`:** chiama `start()` all'avvio, `pump()` quando `scenePhase` diventa `.active`, e `.backgroundTask(.urlSession(AnalysisEngine.sessionIdentifier)) { await AnalysisEngine.shared.handleBackgroundEvents() }`. Il handler termina su `urlSessionDidFinishEvents`, con una continuation.
  - **Mai loggare** la chiave, gli header, il body o la foto. Al massimo si logga lo status code e l'id dell'analisi, solo in `#if DEBUG`.
- **Ruling:** si usa l'upload in background, come preferisce la spec. Se il Task 11 o la prova su iPhone mostrano che non funziona, si passa al fallback della spec (`beginBackgroundTask` più retry al rientro) e lo si documenta nel README. Costo: la notifica arriva solo alla riapertura.
- **Ruling:** la chiave finisce negli header della richiesta che il sistema conserva per l'upload in background. È un componente di sistema sul dispositivo, non un server, quindi è conforme alla spec. Va segnalato a `qa-security`.

- [ ] **Step 1:** implementa engine, notifiche e testi d'errore, e collega `SteakApp` e `HomeView`.
- [ ] **Step 2:** `scripts/check.sh`. Expected: tutto verde. Il motore non ha check standalone, perché la sua logica pura sta nei Task 3-5.
- [ ] **Step 3:** `grep -rn 'print(\|Logger\|os_log' Steak/Photo Steak/Services` non deve mostrare nessuna riga che stampa chiave, header o body.
- [ ] **Step 4:** commit `feat: add background photo analysis engine with notifications`.

---

## Task 8: configurazione del progetto

**Files:**
- Create: `Config/Info.plist`, `Config/Steak.xcconfig`, `Config/Local.xcconfig.example`, `Config/Steak.entitlements`
- Modify: `Steak.xcodeproj/project.pbxproj`, `.gitignore`

**Interfaces:**
- `Config/Info.plist` è un plist parziale con solo `NSAppTransportSecurity → NSAllowsLocalNetworking = true`. Non contiene `NSAllowsArbitraryLoads`. Si collega con `INFOPLIST_FILE = Config/Info.plist` e `GENERATE_INFOPLIST_FILE = YES` resta, così i due si fondono. Sta fuori da `Steak/` per evitare l'errore "Multiple commands produce Info.plist".
- `INFOPLIST_KEY_NSCameraUsageDescription` usa `infoplist.camera` e si aggiunge `INFOPLIST_KEY_NSLocalNetworkUsageDescription` con `infoplist.localNetwork`, in Debug e Release.
- `Config/Steak.xcconfig` è la `baseConfigurationReference` del target in Debug e Release e contiene solo `#include? "Local.xcconfig"`.
- `Config/Local.xcconfig.example` contiene `CODE_SIGN_ENTITLEMENTS = Config/Steak.entitlements` e un commento su cosa abilita.
- `Config/Local.xcconfig` va nel `.gitignore`. L'implementer lo crea in locale copiando l'esempio, per il team dell'utente.
- `Config/Steak.entitlements` contiene `com.apple.developer.usernotifications.time-sensitive = true`.
- **Ruling:** l'entitlement entra solo tramite il `Local.xcconfig` ignorato da git. Motivo: la spec chiede "nessun errore di firma per chi compila dal repo". Costo: chi clona deve copiare un file per avere Time Sensitive, e il README lo spiega (Task 12).

- [ ] **Step 1:** crea i file e modifica il progetto. Preferisci `plutil` e modifiche testuali mirate al pbxproj, con un nuovo `PBXFileReference` per lo xcconfig.
- [ ] **Step 2:** `scripts/check.sh`. Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 3:** esegui `plutil -p` sull'`Info.plist` dell'app compilata (`xcodebuild -showBuildSettings` per trovare `TARGET_BUILD_DIR`). Expected: contiene `NSAllowsLocalNetworking => true`, `NSLocalNetworkUsageDescription`, la nuova `NSCameraUsageDescription` e nessun `NSAllowsArbitraryLoads`.
- [ ] **Step 4:** spostando temporaneamente `Config/Local.xcconfig`, `scripts/check.sh` resta verde. Poi rimettilo al suo posto.
- [ ] **Step 5:** commit `chore: allow local-network HTTP and optional time-sensitive entitlement`.

---

## Task 9: ingresso e contesto (frontend-design)

**Files:**
- Create: `Steak/Views/Photo/PhotoContextSheet.swift`, `Steak/Views/Photo/SystemCameraPicker.swift`, `Steak/Views/Photo/PhotoAnalysisSettingsView.swift`
- Modify: `Steak/Views/Add/AddView.swift`, `Steak/SteakApp.swift` (`MainTabView`: closure per passare al Diario), `Steak/Views/Profile/ProfileView.swift` (sezione "Analisi foto")

**Interfaces:**
- Consumes: `AnalysisEngine` (Task 7), `DishPhotoStore` e `PhotoDate` (Task 6), `AIProviderSettings` e `KeychainStore` (Task 4), `MealPicker` e `NumericField` (Shared), copy deck.
- Produces:
  - `AddView(onPhotoSubmitted: () -> Void)`. `MainTabView` passa `{ selection = .home }`.
  - `PhotoAnalysisSettingsView()`, usata sia da Profilo sia dalla sheet "non configurato".
- Comportamento:
  - Nella tab Aggiungi ci sono il pulsante `add.photoButton` (fotocamera di sistema, `UIImagePickerController` con `.camera`) e accanto `add.libraryButton` (`PhotosPicker` a selezione multipla, `matching: .images`). Mentre la fotocamera di sistema è aperta lo scanner va messo in pausa. Il layout lo decide `frontend-design` con le regole della rifinitura.
  - Se `settings.issue(hasKey:) != nil`, il tocco apre una sheet con `settings.notConfigured.explain` e la `PhotoAnalysisSettingsView`.
  - Il rullino viene caricato come `Data`. La data di scatto è `DishPhotoStore.shootingDate`, altrimenti `Date()`. Per la fotocamera è `Date()`. L'immagine passa per `prepareJPEG`.
  - `PhotoContextSheet`:
    - mostra anteprima o miniature, il campo dettaglio, i 5 chip, `MealPicker` e "Analizza";
    - con più foto ogni miniatura ha il suo dettaglio e i suoi chip, e un solo "Analizza" vale per tutte;
    - il pasto predefinito è `MealType.suggested(for: data di scatto)`.
  - "Analizza", per ogni foto:
    1. `DishPhotoStore.save`.
    2. Crea `FoodEntry(name: entry.analyzingName, …zeri…, mealType, day: startOfDay(data), origin: .photoAI)` con `createdAt = data` e l'analisi `queued`.
    3. Salva il contesto; se il salvataggio fallisce, rollback ed eliminazione dei file appena scritti.

    Poi, una volta per tutte: `AnalysisEngine.shared.pump()`, `await AnalysisNotifications.requestAuthorizationIfNeeded()`, chiusura della sheet e `onPhotoSubmitted()`.
  - `PhotoAnalysisSettingsView`:
    - provider (`Picker`);
    - per Anthropic, il modello (Sonnet o Haiku);
    - per il provider compatibile, URL base (tastiera `.URL`, senza autocorrezione né maiuscole) e nome del modello;
    - la chiave come `SecureField`. Se è già salvata si mostrano solo `settings.key.saved` più "Sostituisci" e "Rimuovi": il valore non torna mai in chiaro;
    - il messaggio di `issue(hasKey:)` sotto i campi;
    - `settings.footer.privacy` come footer.
  - In Profilo, una sezione "Analisi foto" con una `NavigationLink` a `PhotoAnalysisSettingsView` e un riepilogo: "Anthropic · Sonnet 5.5" oppure `error.notConfigured`.
  - Accessibilità:
    - ogni chip è un toggle con `.isSelected`;
    - le miniature hanno l'etichetta "Foto 1 di 3";
    - con AX3 tutto è raggiungibile e non ci sono testi troncati.

- [ ] **Step 1:** `frontend-design` legge `Documentation/UI/Design.md`, il copy deck e le schermate esistenti di Add e Profilo, poi implementa.
- [ ] **Step 2:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 3:** commit `feat: add photo capture, context and analysis settings screens`.

---

## Task 10: revisione, domande, diario e Home (frontend-design)

**Files:**
- Create: `Steak/Views/Photo/DishReviewSheet.swift`, `Steak/Views/Photo/PendingDishesCard.swift`
- Modify: `Steak/Shared/FoodEntryRow.swift`, `Steak/Views/Home/HomeView.swift`, `Steak/SteakApp.swift` (`MainTabView`: `.sheet(item: $engine.route)`)

**Interfaces:**
- Consumes: `PhotoRoute`, `AnalysisEngine.requestRevision/retry`, `RevisionMerge` (indirettamente), `[AnalysisIngredient].totals`, `NumericField`, `MealPicker`, `ToastCenter`, copy deck.
- Produces:
  - `DishReviewSheet(analysisID: UUID)`, presentata da `MainTabView` per `engine.route` e da `HomeView` al tocco su una voce con `origin == .photoAI`. Le voci senza foto continuano ad aprire `EditFoodEntrySheet`.
  - `FoodEntryRow(entry:accessibilityStatus:badge:)`. La label VoiceOver diventa `entry.accessibilityDescription + ", " + accessibilityStatus`, quando lo stato è presente.
- Comportamento di `DishReviewSheet`:
  - **`queued` / `analyzing`:** foto, `status.analyzing` e un indicatore. Le azioni sono disattivate, così non possono partire due analisi concorrenti.
  - **`needsDetail`:** per ogni domanda, le risposte suggerite come chip a scelta singola più il testo libero. `questions.send` diventa possibile quando c'è almeno una risposta. Le risposte vengono formattate come righe `Domanda: … — Risposta: …` e passano per `requestRevision`, poi la sheet si chiude.
  - **`toConfirm` / `confirmed`:**
    - foto, nome e `confirm.kcalLine` (`~640 kcal · affidabilità media`), con `confidenceReason` se l'affidabilità è `low`;
    - le macro, i grammi di ogni ingrediente con `NumericField` e il ricalcolo immediato con `.totals` in stato locale. Una modifica imposta `isManual = true`;
    - `MealPicker`;
    - il primario `confirm.confirm`, oppure `confirm.save` se la voce è già confermata. Scrive ingredienti, totali e pasto, imposta `confirmed`, chiama `remove` sulla notifica, poi il toast `toast.confirmed` e l'haptic di successo;
    - il secondario `confirm.problem` apre un campo di testo. `confirm.sendCorrection` salva prima le modifiche manuali, poi chiama `requestRevision`;
    - chiudere senza confermare scarta le modifiche locali.
  - **`failed`:** `userMessage` dell'errore, `error.retry` (`engine.retry`), `error.openSettings` se `opensSettings`, ed elimina.
- Comportamento del diario:
  - Il badge della riga è:
    - `ProgressView` con `status.analyzing` per `queued` e `analyzing`;
    - `status.toConfirm` o `status.needsDetail` come capsula;
    - `status.failed`;
    - per le voci confermate, un'icona AI (`sparkles`) con la label `status.confirmedA11y`.
  - Le voci provvisorie contano nei totali, senza nessuna modifica a `ShareSummary`.
  - `PendingDishesCard` nell'header della lista in Home è una `@Query` su `DishAnalysis` con `statusRaw == needsDetail`, di tutti i giorni. Mostra miniatura e nome, il tocco apre `.review(id)`, e la card sparisce quando la query è vuota.
- Accessibilità:
  - la foto è decorativa, il nome no;
  - i chip delle risposte hanno `.isSelected`;
  - i totali vengono annunciati dopo una modifica dei grammi;
  - con Riduci movimento non ci sono transizioni a molla.

- [ ] **Step 1:** `frontend-design` implementa.
- [ ] **Step 2:** `scripts/check.sh`. Expected: tutto verde.
- [ ] **Step 3:** commit `feat: add dish review, questions, diary badges and pending card`.

---

## Task 11: revisione UI sul simulatore (frontend-review)

**Files:** nessuno in scrittura per il revisore. Le correzioni le applica `frontend-design`.

- [ ] **Step 1:** `frontend-review` usa il device "Steak UI Review" (hostId `local`, deviceId `772AB329-BC89-4D5B-8E7B-3208C625ECBC`) con `device_open`. Le immagini di cibo si caricano con `xcrun simctl addmedia`. Per arrivare a risultati veri senza spendere crediti si usa un endpoint compatibile OpenAI finto.

  **Ruling:** lo script `scripts/fake-vision-server.py` (con `python3 -I`) ascolta su `127.0.0.1:8089`. Restituisce una risposta valida, una con domande, un 529 e un JSON fuori scala, a seconda del dettaglio inviato (`#ok`, `#domande`, `#529`, `#rotto`). Costo se sbagliato: non verifica il formato Anthropic, che però è coperto dal Task 4 e dal Task 13.

  Lo script si committa nel repo: serve anche a chi contribuisce.
- [ ] **Step 2:** percorso da verificare:
  - configurazione mancante → spiegazione → impostazioni;
  - foto dal rullino ×3 → contesto → Analizza → 3 voci "Analisi in corso" → risultati;
  - `#domande` → card in Home → risposte → conferma;
  - correzione;
  - modifica dei grammi → totali;
  - `#529` ×3 → errore → Riprova;
  - `#rotto` → errore e la voce non cambia;
  - eliminazione → Annulla → l'analisi riparte;
  - eliminazione senza annulla → il file sparisce dopo il toast;
  - rete disattivata (Network Link Conditioner o server spento) → "in coda" → rete riattivata → riparte;
  - app sospesa con l'analisi in corso → notifica.
  - Tutto il percorso va ripetuto anche con VoiceOver e con AX3.
- [ ] **Step 3:** le correzioni le fa `frontend-design`, poi si fa una ri-verifica mirata. Commit `fix: address photo flow review`.

---

## Task 12: README (copywriting, Antigravity)

**Files:**
- Modify: `README.md`, più gli screenshot se `frontend-review` li ha prodotti

- [ ] **Step 1:** delega a Antigravity con la regola «Scrittura non-codice» e la sezione «README.md: template obbligatorio» di `~/.claude/roles/copywriting.md` più `~/.claude/skills/readme-template/BLANK_README.md`. Il README deve contenere:
  - la sezione **Privacy**: foto e contesto vanno solo al provider scelto, mentre profilo, diario e chiave restano sul telefono e la chiave sta nel Keychain;
  - la **configurazione** con Anthropic: una chiave della Claude Console e l'attivazione dei crediti Max da claude.ai → Impostazioni → Fatturazione → "API credits". Va **consigliato un limite di spesa per workspace**;
  - la configurazione con un modello locale (Ollama o LM Studio: URL `http://<ip>:<porta>/v1`, permesso di rete locale, `response_format` richiesto);
  - Time Sensitive tramite `Config/Local.xcconfig`;
  - il limite noto dell'upload in background, se si è usato il fallback.
- [ ] **Step 2:** commit `docs: document photo analysis setup and privacy`.

---

## Task 13: prova reale (serve l'ok dell'utente)

**Files:**
- Create: `scripts/photo-eval.sh`, `Tests/Eval/PhotoEval.swift`

- [ ] **Step 1:** scrivi `scripts/photo-eval.sh <cartella-di-jpeg>`. Compila `Steak/Models` e `Steak/Services` con `Tests/Eval/PhotoEval.swift`, che legge la chiave dal file passato in `STEAK_EVAL_KEY_FILE` (mai come argomento e mai stampata). Per ogni foto:
  1. ridimensiona con `sips -Z 1568`;
  2. invia una richiesta con `AnalysisRequestBuilder` e Sonnet 5.5;
  3. stampa piatto, ingredienti, totali, affidabilità, domande e `usage` se presente.
- [ ] **Step 2:** **ferma tutto e chiedi all'utente**: l'ok alla spesa (stima sotto i $0,50) e circa 10 foto vere. La chiave si chiede con `request_secret` (`delivery: "file"`).
- [ ] **Step 3:** esegui la prova, leggi i risultati con l'utente e, se serve, aggiusta il prompt (Task 4). Ogni modifica al prompt va rieseguita su `scripts/check.sh`.
- [ ] **Step 4:** commit `chore: add real-photo evaluation script` (senza foto né output).

---

## Task 14: qa-security e chiusura

- [ ] **Step 1:** review finale dell'intero branch (sdd final review).
- [ ] **Step 2:** `qa-security` su Antigravity (`thought_level: high`, ruolo `~/.claude/roles/qa-security.md`), con questi controlli espliciti:
  - l'eccezione ATS limitata a `NSAllowsLocalNetworking`;
  - il Keychain, con accessibilità e trim della chiave;
  - nessun log di chiave, header, body o foto;
  - la validazione delle risposte;
  - i file in `Caches/AnalysisUploads` cancellati dopo l'uso;
  - la chiave negli header dell'upload in background (Ruling del Task 7);
  - le foto cancellate con l'eliminazione e con l'azzeramento.
- [ ] **Step 3:** le segnalazioni `CRITICO` e `ALTO` si correggono e si ri-verificano. Poi il riepilogo all'utente e il merge `--no-ff` su `main` **solo dopo il suo ok**.
- [ ] **Step 4:** checklist per l'iPhone vero, per l'utente:
  - upload in background a schermo bloccato;
  - notifica Time Sensitive;
  - permesso di rete locale negato e poi concesso;
  - fotocamera di sistema e data EXIF dal rullino;
  - VoiceOver reale.
