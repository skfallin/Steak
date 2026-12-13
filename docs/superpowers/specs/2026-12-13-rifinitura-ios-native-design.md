# Steak: rifinitura iOS-native — design

Data: 2026-12-13 · Stato: approvato · Viene **prima** di `2026-12-13-foto-al-piatto-design.md`.

## Intento

Steak deve sembrare e comportarsi come un'app iOS fatta da Apple, mantenendo la propria identità visiva. L'utente si è lamentato di cose "macchinose", animazioni brutte e comportamenti estranei a iOS. Esempio tipico: lo swipe su una voce del diario per modificarla non ha nemmeno un'animazione decente. Vuole anche un controllo completo di usabilità e accessibilità.

Un audit statico del codice (frontend-review, 2026-12-13) ha trovato 22 problemi: 5 gravi, 10 medi, 7 bassi. Sono elencati sotto, con i riferimenti al codice. L'audit non ha eseguito l'app: alcune voci vanno confermate sul simulatore.

## Obiettivi

- Gesture, navigazione, sheet, toolbar, ricerca, conferme e feedback usano i pattern nativi di iOS 26 al posto di implementazioni fatte a mano.
- Ogni cambiamento visibile è animato in modo nativo (spring di sistema, `contentTransition(.numericText())`, transizioni) e rispetta Riduci movimento.
- L'app è usabile con VoiceOver, con Dynamic Type fino alle taglie accessibili, con Riduci trasparenza e con Differenzia senza colore.
- Ogni schermata ha gli stati di caricamento, vuoto, errore e successo.
- I componenti condivisi che la funzione foto riuserà sono pronti: riga del diario, sheet di modifica, campo numerico, toast, stati.

## Non-obiettivi

- Nessun rifacimento dell'identità visiva. Restano i colori, la tipografia (Space Grotesk + SF Pro Rounded), le card piatte, i contorni bordeaux e `Font.steakNumber` per ogni kcal (`Documentation/UI/Design.md`).
- Niente iPad e niente landscape: l'app è solo iPhone e solo verticale.
- Nessuna funzione nuova oltre a quelle elencate: navigazione tra i giorni, toast con Annulla, campo "Giorno" nella modifica.
- Nessuna nuova dipendenza.

## Anti-obiettivi

- Non rendere l'app grigia e anonima. "Nativo" riguarda comportamento, gesture e accessibilità, non l'estetica.
- Non reinventare la fisica delle gesture. Se esiste un componente di sistema, si usa quello.

## Vincoli

- SwiftUI, SwiftData, deployment target iOS 26.0.
- Stringhe UI in italiano.
- `SteakApp.swift` crea il `ModelContainer` con `fatalError` se fallisce. Questo progetto non cambia lo schema SwiftData. Se servisse cambiarlo, vale la regola di migrazione del documento foto.
- I test esistenti (`Tests/*.swift`, compilati con `swiftc` standalone) devono continuare a passare.
- Dopo ogni blocco: revisione di `frontend-review`. Prima del merge su `main`: `qa-security`.

## Decisioni prese con l'utente

1. **Intestazioni.** Home e Aggiungi passano alla navigation bar nativa con large title in Space Grotesk, che collassa allo scroll. L'aspetto è già configurato in `SteakApp.init`. "steak." diventa il titolo della Home. Il pulsante di condivisione va in toolbar. Il Profilo usa già questo schema.
   - *Scelta dell'orchestratore:* la data del giorno mostrato va in `.navigationSubtitle` (es. "Oggi, 13 dicembre"; "Ieri"; "Sabato 12 dicembre").
   - L'illustrazione `SteakIllustration` resta visibile nella Home. Dove metterla lo decide `frontend-design`, per esempio nella prima sezione accanto all'anello.
2. **Swipe del diario.** Si passa a `List` + `.swipeActions`, con full-swipe per eliminare, un toast "Eliminato · Annulla" e un `.contextMenu`. Toccare la riga apre la modifica.
3. **Ricerca.** Il pannello custom a due ancore (`AddView.swift` ~417-433, `SearchPanelAnchors`) viene sostituito dalla ricerca nativa iOS 26: `.searchable` e `.searchToolbarBehavior(.minimize)`, con la camera come sfondo e i risultati mostrati quando `isSearching` è vero.
   - *Scelta dell'orchestratore:* la ricerca parte **all'invio** (tasto "Cerca"), non mentre si digita.
   - Il motivo: Open Food Facts permette 10 ricerche al minuto e `OFFSearchRateLimiter` ne lascia passare una ogni 6 s. Con la ricerca mentre si digita, le correzioni resterebbero in attesa fino a 6 s.
   - Il campo usa `.submitLabel(.search)`, così l'invio è evidente.
4. **Onboarding da 8 a 4 passi:**
   - benvenuto;
   - "Su di te": nome facoltativo in cima, poi sesso, età, peso e altezza in un unico form;
   - attività e obiettivo;
   - piano.

   Il nome diventa facoltativo. Il Profilo ha già il fallback "Il tuo profilo". `canContinue` non lo richiede più.
5. **Pulsanti "sticker".** `SteakButtonStyle` (contorno e ombra offset) resta solo sulle azioni primarie. Toolbar, swipe e barre usano lo stile di sistema.
6. **La tab "Aggiungi" resta una tab.** Ospiterà anche "Foto al piatto".
7. **Navigazione tra i giorni nel Diario.**
   - Un pulsante calendario in toolbar apre un `DatePicker(.graphical)` in popover o sheet. Il large title nativo non è toccabile, quindi niente "tocca il titolo".
   - Quando non si è su oggi compare un pulsante "Oggi".
   - Il diario mostra il giorno scelto. Anello e totali si riferiscono a quel giorno.
   - È necessaria alla funzione foto: le foto importate dal rullino finiscono nel giorno in cui sono state scattate.
   - Il giorno scelto torna a "oggi" quando l'app torna attiva dopo mezzanotte, a meno che l'utente non stia guardando un altro giorno di proposito: scelta del builder.
   - *Scelta dell'orchestratore:* ciò che si aggiunge dalla tab Aggiungi (barcode, ricerca, manuale) va **sempre su oggi**, anche se il Diario mostra un altro giorno. Così si evita di registrare per sbaglio su un giorno sbagliato.
   - Per spostare una voce su un altro giorno, la sheet di modifica guadagna una riga "Giorno" (`DatePicker` compatto). Il giorno selezionato resta uno stato della Home e non serve condividerlo con l'app.
8. **Ordine.** Prima questo progetto, nei blocchi A→D; poi la funzione foto.
9. **Branch e merge** (*scelta dell'orchestratore*).
   - Un branch `feat/rifinitura-ios` da `main`, con un commit (o più) per blocco.
   - `frontend-review` dopo ogni blocco, un solo `qa-security` e un solo merge su `main` alla fine di D.
   - Non serve che ogni blocco sia rilasciabile da solo, ma ogni blocco deve compilare e passare i test.
   - La funzione foto parte da `main` dopo questo merge.

## Lavoro, per blocchi

Riferimenti: percorsi relativi a `Steak/`. I numeri di riga sono quelli dell'audit e possono essersi spostati.

### Blocco A: Home e diario (sblocca la funzione foto)

- **G1 · Swipe nativo.**
  - Home diventa una `List`:
    - una prima sezione con header, anello e macro, dove le righe hanno inset azzerati, sfondo trasparente e nessun separatore;
    - una `Section` per ogni pasto.
  - Stile della lista: `.listStyle(.plain)`, `.scrollContentBackground(.hidden)`, sfondo `Theme.paper`.
  - Si elimina `FoodEntrySwipeRow` (`HomeView.swift` ~316-423).
  - Azioni di swipe: Elimina (destructive, full-swipe) e Modifica (`.tint(.gray)`: il rosso del tint si confonde con Elimina). Context menu con Modifica ed Elimina.
  - Eliminazione:
    - in `withAnimation`;
    - con `.sensoryFeedback(.warning, …)`;
    - con un toast di 4-5 secondi contenente "Annulla", che ripristina la voce con gli stessi valori, giorno e pasto.
  - Il toast è un componente condiviso: vedi Blocco B.
- **G2 · Riga del diario accessibile.**
  - Si estrae `FoodEntryRow`, condivisa.
  - `accessibilityElement(children: .combine)`, con un label unico (es. "Yogurt greco, Chobani, 100 g, 130 chilocalorie") e un hint "Tocca per modificare". La parola "kcal" ripetuta resta nascosta a VoiceOver.
  - La riga deve prevedere un'area per un badge di stato (servirà per "da confermare" e per l'icona AI).
- **M2 · Numeri animati.** Anello, "Assunte", macro e totali usano `.contentTransition(.numericText(value:))` con `.animation(.smooth, value:)`. Quando si entra nella Home, l'animazione parte dal valore precedente.
- **M3 · Query e mezzanotte.**
  - `@Query` filtrato con `#Predicate` sul giorno selezionato.
  - Ricalcolo quando `scenePhase` torna `.active`.
  - Nel Profilo, il conteggio delle voci usa `fetchCount`.
  - Un `DaySummary` viene calcolato una sola volta per render.
- **M8 · Condivisione.**
  - `ShareLink` con un `Transferable` che renderizza la card in modo lazy (PNG). La scelta dell'ambito passa da un `Menu` con un `ShareLink` per voce.
  - Si eliminano `ShareSheet`, `ShareImage`, `sharedImage` e l'alert `exportFailed`. Restano solo se il builder dimostra che servono ancora.
- **Decisione 1:** navigation bar nativa sulla Home, condivisione in toolbar.
- **Decisione 7:** navigazione tra i giorni.
- **M1 · Scroll edge effect.** `scrollEdgeEffectHidden(true, for: .bottom)` va tolto dal `TabView` (`SteakApp.swift:118`) e limitato ad Aggiungi, se serve lì.

### Blocco B: form e sheet (sblocca la schermata di conferma foto)

- **NumericField condiviso** (M4, M10). Sostituisce le 4 implementazioni attuali: Edit, Manual, Portion e `UnitAwareNumberField`.
  - `LabeledContent` e tutta la riga toccabile.
  - `@FocusState`, `.submitLabel(.next)` e passaggio al campo successivo.
  - Pulsante "Fine" nella toolbar della tastiera.
  - Nessuna larghezza fissa.
  - Il valore corrente è un valore vero, non un placeholder.
- **Sheet.**
  - `presentationDetents` adeguati: la modifica non occupa tutto lo schermo.
  - `interactiveDismissDisabled(isDirty)`, con un `confirmationDialog` "Scarta modifiche?".
  - Toolbar con `.cancellationAction` / `.confirmationAction`.
  - Autofocus sul campo principale.
- **NutritionPreview condivisa.** Va anche in `EditFoodEntrySheet` (oggi solo `PortionPickerSheet` mostra le kcal mentre si cambiano i grammi).
- **Selettore del pasto.** Con Dynamic Type grande, il segmented a 4 voci non deve troncarsi (`ViewThatFits` oppure `.menu`).
- **Toast condiviso + feedback di salvataggio** (G3).
  - Contenuto: "Aggiunto a {Pasto}" con "Annulla".
  - Haptic `.success` e annuncio VoiceOver (`AccessibilityNotification.Announcement`).
  - Usato per aggiunta, eliminazione e, in seguito, conferma foto.

### Blocco C: Aggiungi e scanner

- **G4 · Permesso fotocamera.** Rileggere il permesso fotocamera quando `scenePhase` torna `.active`. Per `.restricted` il messaggio è diverso e non rimanda a Impostazioni.
- **G5 · Ricerca nativa.** Decisione 3. Si eliminano i magic number di padding legati al pannello (B6).
- **M5 · Stati della ricerca.**
  - Vuoto: `ContentUnavailableView.search(text:)`.
  - Errore: icona, messaggio e "Riprova".
  - Caricamento visibile anche se ci sono risultati vecchi.
  - Lookup barcode annullabile.
  - Se una ricerca è in attesa del rate limiter, lo stato lo dice ("Ancora un attimo…") invece di sembrare bloccato.
  - Nel campo di ricerca, autocorrezione e maiuscole disattivate.
- **Scanner.**
  - Togliere la doppia guida (`ScannerView.swift:27` `isGuidanceEnabled` oppure la nostra `Label`, una delle due).
  - Haptic `.success` quando il prodotto viene trovato, non all'inizio del lookup.
  - Torcia con `.buttonStyle(.glass)` (B3).
- **Decisione 1:** navigation bar nativa anche su Aggiungi.

### Blocco D: onboarding, accessibilità trasversale, rifiniture

- **Onboarding a 4 passi** (decisione 4).
  - Transizione con direzione (avanti e indietro) che funziona davvero. Oggi la transizione alla riga 41 è codice morto.
  - Focus e `textContentType` sui campi.
  - Età con `Picker` o `numberPad`, mai `decimalPad`.
  - Haptic di selezione.
  - Transizione animata verso la `MainTabView` alla fine.
  - Angoli di selezione concentrici: stesso raggio dell'`optionCard`.
- **M6 · Accessibilità.**
  - `.accessibilityAddTraits(.isHeader)` su tutti i titoli di sezione, tramite un `SectionHeader` condiviso.
  - `CalorieRing` con un valore completo: rimaste, obiettivo, percentuale.
  - Icone decorative nascoste a VoiceOver.
  - Progresso dell'onboarding letto come "Passo X di N".
  - `.secondary` unificato su `Theme.muted`, con contrasto ≥ 4.5:1 sul fondo crema.
- **Profilo.** Età con `Picker` invece di `Stepper` (B4). La riga "Nome" è toccabile per intero.
- **B1.** Nuova API `Tab(...)` in `MainTabView`. Opzionale: `.tabBarMinimizeBehavior(.onScrollDown)` su Home e Profilo.
- **B7.** Stato premuto visibile sulle righe con `.buttonStyle(.plain)`.
- **Decisione 5.** Verificare che `SteakButtonStyle` resti solo sulle azioni primarie.

## Verifica

Dopo ogni blocco, sul simulatore (iPhone 17 o la taglia più piccola supportata):

- VoiceOver su ogni schermata toccata;
- Dynamic Type a AX3;
- Riduci movimento e Riduci trasparenza;
- tema chiaro e scuro;
- tastiera aperta sulla ricerca.

`frontend-review` rivede ogni blocco. Si fa uno screenshot prima e dopo delle schermate principali. Prima del merge: `qa-security`.

## Lasciato al builder

- Durate e curve esatte delle animazioni, purché siano spring di sistema.
- Aspetto del toast: deve essere coerente con il Liquid Glass e con il design system.
- Popover o sheet per il calendario.
- Come comporre la `List` della Home per mantenere l'aspetto attuale delle card.
- Testo esatto dei messaggi di stato, che passa poi da `copywriting`.
