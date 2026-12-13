# Steak: Foto al piatto — design

Data: 2026-12-13 · Stato: approvato · Viene **dopo** `2026-12-13-rifinitura-ios-native-design.md`, di cui riusa riga del diario, sheet, NumericField, toast e navigazione tra i giorni.

## Intento

Ai pranzi fuori, alle feste e ai matrimoni l'utente non sa cosa mangia: non ci sono un codice a barre né un'etichetta, e la foto è l'unica informazione disponibile. Fa una foto al piatto e un modello AI con capacità visive:

- capisce che piatto è e cosa c'è dentro;
- stima calorie e macro nel modo più accurato possibile;
- fa domande mirate solo quando è davvero incerto, per esempio "Che carne pensi sia?" o "Era fritto o alla griglia?".

L'utente vede sempre il risultato e lo conferma con un tocco, oppure lo corregge a parole. La correzione aggiorna l'analisi esistente e non la rifà da zero.

Oggi Steak lo usa solo l'utente, ma il codice è pubblico su GitHub: altri devono poter replicare la configurazione con la propria chiave o con un proprio modello.

## Contesto e dati verificati

- Errore sulle calorie con la sola foto: circa **36%** (MAPE) per GPT-4o e Claude 3.5 Sonnet su 52 foto (Fridolfsson et al. 2025, PMC12513282). I modelli tendono a **sottostimare**, soprattutto le porzioni grandi.
- Con il contesto dell'utente l'errore scende: per ChatGPT-5 si passa dal 30,5% con la sola foto al 24,4% con una breve descrizione e al 13,9% con foto, ingredienti e quantità (Rodríguez-Jiménez et al. 2025, letto da una sintesi secondaria).
- Le fonti principali di errore sono la porzione, i grassi nascosti (olio, burro, salse), i piatti misti e la differenza tra crudo e cotto.
- Concorrenti come Cal AI, SnapCalorie, MacroFactor e MyFitnessPal Meal Scan vengono criticati per numeri "scatola nera", voci non modificabili dopo il salvataggio e olio dimenticato. Il design risponde a questi tre punti.

## Obiettivi

- Foto → voce nel diario, con nome del piatto, lista ingredienti (grammi e valori per 100 g), kcal, macro e affidabilità.
- Domande mirate quando servono: al massimo 2-3, e solo se la risposta cambia in modo sostanziale le kcal (tipo di carne, fritto o grigliato, quantità di olio o burro, salse). Niente domande di curiosità.
- Conferma sempre richiesta: con un tocco, oppure una correzione in testo libero che modifica solo ciò che è sbagliato.
- La chiave API resta solo sul telefono, nel Keychain, e non passa mai da altri server.
- Due provider: Anthropic (predefinito) oppure qualsiasi endpoint compatibile OpenAI, anche self-hosted.

## Non-obiettivi (prima versione)

- Share extension dal rullino o da altre app.
- Provider Apple FoundationModels on-device. Su iOS 27 accetta immagini, ma richiede iOS 27 e Apple Intelligence. L'architettura deve permetterlo in seguito.
- Database nutrizionale locale (USDA o altri).
- Più piatti distinti in una stessa foto, che verrebbero divisi in più voci.
- Tracciamento dei costi o dei token, sincronizzazione iCloud, video.
- Verifica della chiave alla configurazione: gli errori di chiave emergono al primo utilizzo, con un messaggio chiaro.

## Vincoli

- iOS 26.0, SwiftUI, SwiftData, stringhe in italiano, identità visiva di `Documentation/UI/Design.md`.
- **Migrazione dati.** `SteakApp.swift` crea il `ModelContainer` con `fatalError` se fallisce, quindi una migrazione rotta fa crashare l'app e rischia di far perdere il diario. Ogni nuova proprietà su modelli esistenti deve essere opzionale o avere un default, in modo da passare per la migrazione leggera. In alternativa si introduce un `VersionedSchema` esplicito. Va verificato aprendo un database creato dalla versione attuale.
- Nessuna dipendenza nuova. Swift non ha un SDK Anthropic ufficiale, quindi si usa HTTP diretto (`URLSession`) verso `POST https://api.anthropic.com/v1/messages`. Forme e parametri si prendono dalla documentazione ufficiale, senza andare a memoria.
- La chiave API vive nel Keychain, non in `UserDefaults`, in SwiftData o nei log.
- Le Notifiche Time Sensitive richiedono la capability `com.apple.developer.usernotifications.time-sensitive`. L'utente firma con un Apple Developer Program a pagamento, quindi la capability va attivata.
  - Per chi compila dal repo con un team che non la può includere, la notifica "serve un dettaglio" diventa una notifica normale con livello attivo e la card in Home resta.
  - L'app deve funzionare senza la capability, senza crash né errori di firma per chi compila dal repo.
  - `URLSession` in background va provata su un iPhone vero.

## Approccio scelto: ibrido (l'AI stima, l'app calcola)

Il modello restituisce, per ogni ingrediente:

- nome;
- grammi;
- stato (crudo, cotto, fritto…);
- kcal, proteine, carboidrati e grassi **per 100 g**.

Gli ingredienti sono in un'unica lista, ciascuno con un id stabile. **I totali li calcola l'app**:

```
kcal = Σ grammi × kcal_per_100g / 100
```

e lo stesso vale per le macro.

Perché:

- Se l'utente cambia i grammi a mano, il ricalcolo è immediato e non serve l'AI.
- Una correzione cambia solo gli ingredienti coinvolti, mentre il resto e i totali restano coerenti.
- In futuro si può aggiungere un database per i valori per 100 g senza toccare il resto.

L'errore dominante sta nella porzione e nei grassi nascosti, non nei valori per 100 g, che i modelli conoscono bene.

Approcci scartati:

- **L'AI calcola tutto.** I numeri cambierebbero a ogni correzione e la modifica dei grammi richiederebbe l'AI.
- **Database locale subito.** È molto lavoro, e l'abbinamento ingrediente → voce del database introduce errori nuovi.

## Flusso utente (decisioni prese)

### Ingresso

- **Tab Aggiungi.** Un pulsante "Foto al piatto" apre la fotocamera di sistema. Accanto c'è l'import dal rullino (`PhotosPicker`, selezione multipla).
- **Ogni foto importata diventa un piatto a sé.** I piatti vengono analizzati in parallelo.
- **Giorno e pasto** derivano dall'orario di scatto: data della foto per il rullino, adesso per la fotocamera. Il pasto si ricava con `MealType.suggested(for:)` ed è modificabile.

### Contesto prima dell'analisi (opzionale)

- Schermata con anteprima, un campo "Aggiungi un dettaglio" (la dettatura della tastiera funziona) e chip rapidi: «Fritto», «Con olio/burro», «Con salsa», «Ne ho mangiato metà», «Porzione abbondante». Il testo dei chip è da rifinire con `copywriting`. Il pulsante finale è "Analizza".
- Con la selezione multipla dal rullino c'è una lista compatta di miniature: toccandone una si aggiunge il dettaglio, e un solo "Analizza" vale per tutte.

### Durante e dopo l'analisi

- La voce compare **subito** nel diario come "Analisi in corso" e vale 0 kcal finché non arriva la prima stima.
- **Se il modello è sicuro**, lo stato diventa "da confermare":
  - con l'app aperta si mostra subito la schermata di conferma;
  - altrimenti arriva una notifica normale "Piatto analizzato: conferma".
- **Se il modello ha domande**, lo stato diventa "serve un dettaglio":
  - arriva una notifica **Time Sensitive** che, toccata, apre direttamente le domande;
  - resta anche una card persistente **"Piatti da completare"** in Home finché l'utente non risponde o non conferma.
- In entrambi i casi la stima provvisoria è già visibile nel diario, marcata "da confermare", e **conta nei totali del giorno**.

### Schermata di conferma

- Foto e nome del piatto.
- Kcal con **un solo numero e il livello di affidabilità** ("~640 kcal · affidabilità media"). Se l'affidabilità è bassa compare anche il motivo ("Non so quanto olio c'è").
- Macro.
- Lista ingredienti con grammi **modificabili a mano** (NumericField della rifinitura): il ricalcolo è immediato, senza AI.
- Pulsante primario "Conferma", con toast e haptic di successo.
- Pulsante secondario "No, c'è qualche problema". Apre un campo di testo libero, per esempio "Hai detto maiale, era pollo, il resto è giusto", che avvia una **revisione incrementale**.

### Domande

- Ogni domanda ha delle risposte suggerite toccabili più il testo libero.
- Le risposte avviano una revisione. Dopo la revisione si arriva alla conferma, salvo nuove domande: al massimo un secondo giro.

### Dopo la conferma

- La voce mostra l'**icona AI**, che la distingue da quelle scansionate o inserite a mano.
- Resta **modificabile**: riapri, vedi la foto, cambi i grammi oppure chiedi una nuova correzione all'AI.

### Eliminazione

- Eliminando la voce si eliminano anche analisi e foto.
- Con il toast "Annulla" della rifinitura, il file della foto si cancella solo quando il toast scade.

## Revisione incrementale (contratto)

La richiesta di revisione contiene:

- la foto;
- l'analisi corrente in JSON, con gli id degli ingredienti;
- la correzione o le risposte dell'utente;
- l'elenco degli ingredienti che l'utente ha **modificato a mano**.

Il modello deve restituire l'analisi completa aggiornata rispettando queste regole:

- mantiene gli id degli ingredienti invariati;
- cambia solo ciò che la correzione tocca;
- non cambia i grammi degli ingredienti modificati a mano, salvo che la correzione li citi esplicitamente.

L'app applica il risultato e ricalcola i totali. Se il modello viola il contratto (id spariti senza motivo, grammi manuali cambiati), l'app ripristina i valori manuali.

## Provider

- **Interfaccia comune.** Analizza (foto + contesto) → analisi. Revisiona (foto + analisi + correzione o risposte + vincoli) → analisi.
- **Anthropic:**
  - Messages API, immagine in base64 nel contenuto.
  - Output strutturato con JSON schema (structured outputs). Forma e parametri esatti si verificano sulla documentazione corrente.
  - Modello predefinito **`claude-sonnet-5-5`**, alternativa economica **`claude-haiku-5-5`**, selezionabile.
  - Costo indicativo: circa $0,02 ad analisi con Sonnet e circa $0,001 con Haiku. L'utente usa i $100 al mese di crediti API inclusi nel piano Max.
  - **La chiave è una normale API key della Claude Console**, inviata nell'header `x-api-key`. Non è un token OAuth dell'abbonamento.
  - I crediti Max (verificato sulla pagina ufficiale "API credits for subscribers") si attivano da claude.ai → Impostazioni → Fatturazione → "API credits", collegando un'organizzazione Console. Coprono l'API, scadono a ogni ciclo e, quando finiscono, le richieste si fermano senza addebiti.
  - Nel README va consigliato un limite di spesa per workspace.
- **Compatibile OpenAI:**
  - `POST {baseURL}/chat/completions` con l'immagine come data URI.
  - `response_format` con JSON schema quando supportato. Altrimenti si estrae e si valida il JSON dal testo.
  - URL base e nome del modello li sceglie l'utente. **Per questo provider la chiave è facoltativa**, perché un Ollama o un LM Studio locale non la richiede.
  - **Rete locale** (*scelta dell'orchestratore*, deriva da "uno può usare un modello locale suo"):
    - HTTP in chiaro è permesso **solo** verso indirizzi locali, tramite `NSAllowsLocalNetworking` in ATS. Coperti: IP, `.local`, host senza dominio, per esempio `http://192.168.1.20:11434`.
    - Ogni altro URL deve essere HTTPS: ATS resta attivo per tutto il resto.
    - Va aggiunto `NSLocalNetworkUsageDescription`.
    - Se l'utente nega il permesso di rete locale: messaggio chiaro con link alle Impostazioni.
    - `qa-security` deve controllare questa eccezione.
- **Validazione all'arrivo** (è il confine di fiducia). Grammi e valori per 100 g devono essere numeri finiti, ≥ 0 e plausibili (per esempio kcal per 100 g ≤ 900). Il nome non può essere vuoto. Una risposta non valida è un errore, non un dato.
- **Immagine.** JPEG compresso, circa 200-300 KB. Il lato lungo è ridimensionato al massimo che il provider usa senza riscalare: valore da documentazione. È lo stesso file salvato in locale.

## Impostazioni: Profilo → "Analisi foto"

- **Provider:** Anthropic oppure Compatibile OpenAI.
- **Chiave.** `SecureField`, salvata nel Keychain, mai più mostrata in chiaro dopo il salvataggio: si può solo sostituire o rimuovere.
- **Modello.** Per Anthropic si sceglie tra Sonnet 5.5 (predefinito) e Haiku 5.5. Per il provider personalizzato: URL base e nome modello.
- **Senza configurazione** il pulsante "Foto al piatto" resta visibile, ma spiega come configurare e porta alle impostazioni.

## Dati

- **FoodEntry** resta la voce del diario. I suoi totali (`calories`, `protein`, `carbs`, `fat`, `grams`) sono **sempre** la somma degli ingredienti, così Home, anello e share card funzionano senza modifiche.
- **Da aggiungere a FoodEntry** (opzionali, compatibili con la migrazione):
  - l'origine: manuale, barcode, ricerca o foto AI;
  - una relazione verso l'analisi.
- **Nuovo modello per l'analisi:**
  - percorso della foto;
  - stato: in coda, in analisi, serve un dettaglio, da confermare, confermato, errore;
  - affidabilità (alta, media, bassa) e il suo motivo;
  - domande aperte con risposte suggerite;
  - dettaglio e chip inseriti dall'utente;
  - ingredienti, ciascuno con id, nome, stato, grammi, valori per 100 g e il flag "modificato a mano";
  - provider e modello usati;
  - ultimo errore.
- **Foto:** un file JPEG in Application Support (non nel rullino, non in SwiftData), eliminato insieme alla voce.

## Rete, background e affidabilità

- **Coda persistente.** Le analisi in attesa sopravvivono alla chiusura dell'app. Senza rete restano "in coda" e ripartono da sole quando la rete torna (`NWPathMonitor`) o quando l'app torna attiva.
- **App sospesa.** L'utente blocca il telefono subito dopo "Analizza".
  - Preferenza: `URLSession` in background (upload task con il corpo su file e `.backgroundTask(.urlSession)`), così la richiesta finisce e l'app viene risvegliata per salvare il risultato e mandare la notifica.
  - Se il provider o la dimensione rendono impraticabile questa strada: `beginBackgroundTask` più un retry al rientro. In quel caso il builder documenta il limite: la notifica arriva solo alla riapertura.
- **Errori:**
  - chiave non valida (401/403): messaggio e link alle impostazioni;
  - limite o crediti esauriti (429 o errore di billing): messaggio chiaro;
  - errore del server (5xx) o timeout: retry automatico con backoff, al massimo 3 tentativi, poi stato errore con "Riprova";
  - "non è cibo": stato errore con il messaggio del modello.

## Privacy

- La foto del piatto e il testo di contesto partono **solo** verso il provider scelto dall'utente. Profilo, diario e chiave restano sul telefono.
- Il README (sezione Privacy) va aggiornato. Il testo lo scrive `copywriting` e il formato segue la skill `readme-template`.

## Verifica

- **Test unitari** (stile `Tests/*.swift` con `swiftc`):
  - calcolo dei totali dagli ingredienti;
  - decodifica e validazione della risposta (anche con risposte malformate e valori fuori scala);
  - merge della revisione che protegge i grammi manuali e gli id.
- **Migrazione.** Si apre un database creato dalla versione attuale di Steak e si controlla che le voci ci siano tutte.
- **Prova reale.** Prima del merge, circa 10 foto vere analizzate con Sonnet 5.5, per controllare prompt e schema. Costo stimato meno di $0,50, e si esegue solo con l'ok dell'utente.
- **Simulatore:** flusso completo con VoiceOver, Dynamic Type AX3, rete assente e poi presente, app sospesa durante l'analisi.
- `frontend-review` sulle nuove schermate, `qa-security` prima del merge, con attenzione a Keychain, log e validazione delle risposte.

## Lasciato al builder

- Testo del prompt e nomi dei campi del JSON schema, purché rispettino il contratto sopra.
- Parametri esatti di compressione e ridimensionamento, entro circa 200-300 KB.
- Layout delle schermate di contesto, conferma e domande, a cura di `frontend-design` con le regole della rifinitura e del Design.md.
- Copy dei chip, delle notifiche e degli errori, a cura di `copywriting`.
- Gestione di due analisi concorrenti sulla stessa voce: basta impedirla, per esempio disattivando "Correggi" mentre un'analisi è in corso.
