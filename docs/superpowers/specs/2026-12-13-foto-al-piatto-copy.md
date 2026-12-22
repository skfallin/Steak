# Steak: copy deck per «Foto al piatto»

Data: 2026-12-13 · Tono: diretto, calmo, dando del tu, senza punti esclamativi. I segnaposto `{kcal}`, `{livello}` e `{motivo}` restano letterali.

| chiave | testo | note |
| --- | --- | --- |
| `chip.fried` | Fritto | Schermata contesto, chip rapido. Max 15 caratteri, 1 riga fino a AX3. VoiceOver: «Fritto, pulsante» + stato selezionato/non selezionato. |
| `chip.fried.prompt` | Il piatto era fritto. | Frase aggiunta al prompt del modello quando `chip.fried` è attivo. Non visibile in UI. Max 80 caratteri. VoiceOver: non letto. |
| `chip.oilButter` | Con olio/burro | Schermata contesto, chip rapido. Max 20 caratteri, 1 riga fino a AX3. VoiceOver: «Con olio o burro, pulsante» + stato selezionato/non selezionato. |
| `chip.oilButter.prompt` | Il piatto è cucinato o condito con olio o burro. | Frase aggiunta al prompt del modello quando `chip.oilButter` è attivo. Non visibile in UI. Max 80 caratteri. VoiceOver: non letto. |
| `chip.sauce` | Con salsa | Schermata contesto, chip rapido. Max 15 caratteri, 1 riga fino a AX3. VoiceOver: «Con salsa, pulsante» + stato selezionato/non selezionato. |
| `chip.sauce.prompt` | Il piatto contiene salsa o condimento. | Frase aggiunta al prompt del modello quando `chip.sauce` è attivo. Non visibile in UI. Max 80 caratteri. VoiceOver: non letto. |
| `chip.half` | Ne ho mangiato metà | Schermata contesto, chip rapido. Max 22 caratteri, max 2 righe a AX3. VoiceOver: «Ne ho mangiato metà, pulsante» + stato selezionato/non selezionato. |
| `chip.half.prompt` | Ho mangiato solo metà della porzione nella foto. | Frase aggiunta al prompt del modello quando `chip.half` è attivo. Non visibile in UI. Max 80 caratteri. VoiceOver: non letto. |
| `chip.large` | Porzione abbondante | Schermata contesto, chip rapido. Max 22 caratteri, max 2 righe a AX3. VoiceOver: «Porzione abbondante, pulsante» + stato selezionato/non selezionato. |
| `chip.large.prompt` | La porzione è abbondante rispetto a una porzione normale. | Frase aggiunta al prompt del modello quando `chip.large` è attivo. Non visibile in UI. Max 80 caratteri. VoiceOver: non letto. |
| `add.photoButton` | Foto al piatto | Tab Aggiungi, pulsante primario per aprire la fotocamera. Max 20 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Foto al piatto, pulsante. Apri la fotocamera per fotografare un piatto». |
| `add.libraryButton` | Scegli foto | Tab Aggiungi, pulsante secondario accanto a «Foto al piatto» per aprire `PhotosPicker` (selezione multipla). Max 18 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Scegli foto, pulsante. Importa una o più foto dalla libreria». |
| `context.title` | Dettagli piatto | Barra di navigazione della schermata di contesto prima dell'analisi. Max 20 caratteri, 1 riga fino a AX3. VoiceOver: «Dettagli piatto, intestazione». |
| `context.detailPlaceholder` | Aggiungi un dettaglio | Segnaposto del campo testo libero nella schermata di contesto (supporta dettatura). Max 28 caratteri, 1 riga fino a AX3. VoiceOver: «Aggiungi un dettaglio, campo di testo». |
| `context.analyze` | Analizza | Pulsante primario nella schermata di contesto (vale per una o più foto). Max 15 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Analizza, pulsante». |
| `entry.analyzingName` | Foto del piatto | Nome provvisorio della voce nel diario prima della prima stima. Finché non c'è una stima la riga non mostra grammi e kcal: lo stato lo dice il badge. Max 22 caratteri, 1 riga fino a AX3. VoiceOver: «Foto del piatto, Stato: in analisi». |
| `status.queued` | In coda | Badge di stato nella riga del diario quando manca la rete o l'analisi attende il turno. Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Stato: in coda». |
| `status.analyzing` | In analisi | Badge di stato nella riga del diario durante la richiesta al provider. Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Stato: in analisi». |
| `status.needsDetail` | Serve un dettaglio | Badge di stato nella riga del diario e nella card Home quando il modello ha domande aperte. Max 22 caratteri, max 2 righe a AX3. VoiceOver: «Stato: serve un dettaglio». |
| `status.toConfirm` | Da confermare | Badge di stato nella riga del diario quando la stima provvisoria è pronta. Max 18 caratteri, 1 riga fino a AX3. VoiceOver: «Stato: da confermare». |
| `status.failed` | Analisi non riuscita | Badge di stato nella riga del diario in caso di errore definitivo. Max 24 caratteri, max 2 righe a AX3. VoiceOver: «Stato: analisi non riuscita». |
| `status.confirmedA11y` | Stimato da foto con AI | Etichetta accessibilità dell'icona AI sulla voce confermata nel diario. Non visibile come testo. Max 35 caratteri. VoiceOver: «Stimato da foto con AI». |
| `confirm.kcalLine` | ~{kcal} kcal · affidabilità {livello} | Schermata di conferma, riga calorie e affidabilità sotto il nome del piatto. `{kcal}` è un intero, `{livello}` usa `confidence.*`. Max 42 caratteri, max 2 righe a AX3. VoiceOver: «Circa {kcal} chilocalorie, affidabilità {livello}». |
| `confidence.high` | alta | Valore per `{livello}` in `confirm.kcalLine` quando l'affidabilità è alta. Max 10 caratteri, minuscolo. VoiceOver: letto dentro `confirm.kcalLine` («affidabilità alta»). |
| `confidence.medium` | media | Valore per `{livello}` in `confirm.kcalLine` quando l'affidabilità è media. Max 10 caratteri, minuscolo. VoiceOver: letto dentro `confirm.kcalLine` («affidabilità media»). |
| `confidence.low` | bassa | Valore per `{livello}` in `confirm.kcalLine` quando l'affidabilità è bassa (seguito dal motivo del modello). Max 10 caratteri, minuscolo. VoiceOver: letto dentro `confirm.kcalLine` («affidabilità bassa»). |
| `confirm.confirm` | Conferma | Schermata di conferma, pulsante primario. Max 14 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Conferma, pulsante». |
| `confirm.problem` | No, c'è qualche problema | Schermata di conferma, pulsante secondario che apre il campo di correzione incrementale. Max 28 caratteri, max 2 righe a AX3. VoiceOver: «No, c'è qualche problema, pulsante. Apri il campo per correggere la stima». |
| `confirm.correctionPlaceholder` | Es. era pollo, non maiale | Segnaposto del campo testo libero per la correzione incrementale. Max 32 caratteri, max 2 righe a AX3. VoiceOver: «Esempio: era pollo, non maiale, campo di testo». |
| `confirm.sendCorrection` | Aggiorna stima | Pulsante di invio della correzione incrementale. Max 18 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Aggiorna stima, pulsante». |
| `confirm.save` | Salva | Pulsante per salvare le modifiche manuali ai grammi su una voce già confermata. Max 12 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Salva, pulsante». |
| `toast.confirmed` | Piatto confermato | Toast breve dopo il tocco su «Conferma», accompagnato da haptic di successo. Max 24 caratteri, 1 riga fino a AX3. VoiceOver: annunciato come notifica breve («Piatto confermato»). |
| `questions.title` | Serve un dettaglio | Barra di navigazione della schermata domande. Max 22 caratteri, 1 riga fino a AX3. VoiceOver: «Serve un dettaglio, intestazione». |
| `questions.freeTextPlaceholder` | Scrivi una risposta | Segnaposto del campo testo libero sotto ogni domanda del modello. Max 24 caratteri, 1 riga fino a AX3. VoiceOver: «Scrivi una risposta, campo di testo». |
| `questions.send` | Invia | Pulsante primario per inviare le risposte alle domande e avviare la revisione. Max 12 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Invia, pulsante». |
| `home.cardTitle` | Piatti da completare | Intestazione della card persistente in Home finché ci sono piatti con domande aperte o da confermare. Max 24 caratteri, 1 riga fino a AX3. VoiceOver: «Piatti da completare, intestazione». |
| `home.cardRowA11y` | Apri per completare la stima del piatto | Suggerimento di accessibilità (`accessibilityHint`) di ogni riga nella card «Piatti da completare». Non visibile come testo. Max 50 caratteri. VoiceOver: letto dopo nome piatto e stato. |
| `notif.toConfirm.title` | Piatto analizzato: conferma | Titolo della notifica locale normale quando il modello è sicuro e l'app è in background. Max 35 caratteri. VoiceOver: letto come titolo della notifica. |
| `notif.toConfirm.body` | La stima è pronta nel diario. Tocca per controllare e confermare. | Corpo della notifica locale normale. Max 90 caratteri, max 2 righe su schermata di blocco. VoiceOver: letto come testo della notifica. |
| `notif.needsDetail.title` | Serve un dettaglio sul piatto | Titolo della notifica locale (Time Sensitive se disponibile) quando il modello ha domande. Max 35 caratteri. VoiceOver: letto come titolo della notifica. |
| `notif.needsDetail.body` | Rispondi a una domanda per completare la stima. | Corpo della notifica locale quando servono dettagli. Max 80 caratteri, max 2 righe su schermata di blocco. VoiceOver: letto come testo della notifica. |
| `error.invalidKey` | La chiave API non è valida. Controllala o sostituiscila in Impostazioni. | Errore HTTP 401/403 nella scheda errore della voce, abbinato a `error.openSettings`. Max 90 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Apri Impostazioni». |
| `error.rateLimited` | Hai raggiunto il limite di richieste del provider. Attendi qualche minuto e riprova. | Errore HTTP 429 nella scheda errore della voce, abbinato a `error.retry`. Max 100 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Riprova». |
| `error.billing` | Crediti esauriti o fatturazione non attiva sul provider. Verifica il conto del provider e riprova. | Errore di billing/crediti nella scheda errore della voce, abbinato a `error.retry`. Max 110 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Riprova». |
| `error.server` | Il provider ha riscontrato un errore temporaneo. Riprova tra poco. | Errore HTTP 5xx dopo i tentativi automatici, abbinato a `error.retry`. Max 85 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Riprova». |
| `error.timeout` | L'analisi ha impiegato troppo tempo. Controlla la connessione e riprova. | Errore timeout dopo i tentativi automatici, abbinato a `error.retry`. Max 85 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Riprova». |
| `error.offline` | Nessuna connessione. L'analisi resta in coda e ripartirà appena torni online. | Avviso nella voce quando manca la rete. Max 90 caratteri, max 3 righe a AX3. VoiceOver: letto come stato informativo della voce. |
| `error.localNetworkDenied` | Permesso di rete locale negato. Attivalo per Steak nelle Impostazioni di iOS per usare il server locale. | Errore quando iOS nega il permesso di rete locale verso un endpoint locale, abbinato a `error.openSettings`. Max 120 caratteri, max 4 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Apri Impostazioni». |
| `error.refused` | Il modello non ha potuto analizzare questa foto. Scatta un'altra foto più chiara o inserisci il piatto a mano. | Errore quando il provider rifiuta la richiesta o l'immagine. Max 120 caratteri, max 4 righe a AX3. VoiceOver: letto come testo errore. |
| `error.truncated` | La risposta del modello è arrivata incompleta. Riprova tra poco. | Errore quando il JSON viene troncato per limite di token, abbinato a `error.retry`. Max 80 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima del pulsante «Riprova». |
| `error.notFood` | Non sembra un piatto: {motivo}. Elimina questa voce e riprova con un'altra foto. | Errore quando il modello segnala che la foto non contiene cibo. `{motivo}` è il motivo restituito dal modello. Max 120 caratteri (escluso `{motivo}`), max 4 righe a AX3. VoiceOver: letto integralmente con il motivo. |
| `error.invalidResponse` | Risposta del modello non leggibile. Riprova oppure cambia modello in Impostazioni. | Errore di decodifica o validazione (valori fuori scala o campi mancanti), abbinato a `error.retry` e `error.openSettings`. Max 95 caratteri, max 3 righe a AX3. VoiceOver: letto come testo errore prima delle azioni. |
| `error.notConfigured` | Configura un provider AI in Impostazioni per analizzare le foto dei piatti. | Messaggio mostrato quando manca la configurazione, abbinato a `error.openSettings`. Max 90 caratteri, max 3 righe a AX3. VoiceOver: letto prima del pulsante «Apri Impostazioni». |
| `error.retry` | Riprova | Pulsante di azione su errori recuperabili. Max 12 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Riprova, pulsante». |
| `error.openSettings` | Apri Impostazioni | Pulsante di azione per aprire le impostazioni di «Analisi foto» o di iOS. Max 20 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Apri Impostazioni, pulsante». |
| `settings.title` | Analisi foto | Voce in Profilo e titolo della schermata impostazioni dedicata. Max 18 caratteri, 1 riga fino a AX3. VoiceOver: «Analisi foto, intestazione» (o pulsante nella lista Profilo). |
| `settings.provider.anthropic` | Anthropic | Opzione del selettore Provider nelle impostazioni. Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Anthropic». |
| `settings.provider.openAI` | Compatibile OpenAI | Opzione del selettore Provider nelle impostazioni per endpoint personalizzati o locali. Max 22 caratteri, 1 riga fino a AX3. VoiceOver: «Compatibile OpenAI». |
| `settings.model.sonnet` | Sonnet 5.5 | Opzione del selettore modello Anthropic (predefinito). Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Sonnet 5.5». |
| `settings.model.haiku` | Haiku 5.5 | Opzione del selettore modello Anthropic (alternativa economica). Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Haiku 5.5». |
| `settings.key.placeholder` | Incolla la chiave API | Segnaposto del `SecureField` per la chiave API quando nessuna chiave è salvata. Max 26 caratteri, 1 riga fino a AX3. VoiceOver: «Incolla la chiave API, campo di testo protetto». |
| `settings.key.saved` | Chiave salvata nel portachiavi | Stato mostrato al posto della chiave in chiaro dopo il salvataggio nel Keychain. Max 34 caratteri, max 2 righe a AX3. VoiceOver: «Chiave salvata nel portachiavi». |
| `settings.key.replace` | Sostituisci chiave | Pulsante per inserire una nuova chiave API al posto di quella salvata. Max 20 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Sostituisci chiave, pulsante». |
| `settings.key.remove` | Rimuovi chiave | Pulsante distruttivo per eliminare la chiave dal Keychain (con conferma di sistema). Max 18 caratteri, 1-3 parole, 1 riga fino a AX3. VoiceOver: «Rimuovi chiave, pulsante». |
| `settings.baseURL` | URL base | Etichetta del campo URL per il provider «Compatibile OpenAI». Max 14 caratteri, 1 riga fino a AX3. VoiceOver: «URL base, campo di testo». |
| `settings.customModel` | Nome modello | Etichetta del campo nome modello per il provider «Compatibile OpenAI». Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Nome modello, campo di testo». |
| `settings.keyOptional` | Chiave API (facoltativa) | Etichetta del campo chiave per il provider «Compatibile OpenAI» (es. Ollama o LM Studio). Max 28 caratteri, max 2 righe a AX3. VoiceOver: «Chiave API, facoltativa, campo di testo protetto». |
| `settings.insecureURL` | Usa HTTPS per indirizzi esterni. HTTP è ammesso solo sulla rete locale. | Messaggio di validazione sotto `settings.baseURL` quando si inserisce un URL HTTP non locale. Max 85 caratteri, max 3 righe a AX3. VoiceOver: letto come errore del campo URL base. |
| `settings.footer.privacy` | Foto e dettagli vengono inviati solo al provider che hai scelto. La chiave API resta nel portachiavi del telefono e nessun server di Steak è coinvolto. | Footer privacy nella schermata Impostazioni → «Analisi foto». Max 170 caratteri, leggibile a AX3 senza troncamenti. VoiceOver: letto integralmente come nota di chiusura sezione. |
| `settings.notConfigured.explain` | Per analizzare le foto dei piatti scegli un provider e inserisci la tua chiave API in Impostazioni. Con un server locale compatibile OpenAI la chiave è facoltativa. | Testo esplicativo mostrato quando si tocca «Foto al piatto» senza configurazione attiva, seguito da `error.openSettings`. Max 180 caratteri, leggibile a AX3. VoiceOver: letto integralmente prima del pulsante «Apri Impostazioni». |
| `infoplist.camera` | Steak usa la fotocamera per scansionare i codici a barre dei prodotti e fotografare i tuoi piatti. | `NSCameraUsageDescription` in `Info.plist`. Copre sia codici a barre sia foto dei piatti. Max 120 caratteri. VoiceOver: letto nell'avviso di sistema iOS. |
| `infoplist.localNetwork` | Steak usa la rete locale per collegarsi al tuo server AI personalizzato, come Ollama o LM Studio. | `NSLocalNetworkUsageDescription` in `Info.plist`. Max 120 caratteri. VoiceOver: letto nell'avviso di sistema iOS. |

## Aggiunte in implementazione

Testi nati durante l'implementazione. Dove esisteva già un testo equivalente si riusa quello: «Fine» chiude le schede (come in Aggiungi), il titolo della scheda confermata è `toast.confirmed`, quello della scheda da confermare è `status.toConfirm`, l'errore senza codice ricade su `status.failed`, e gli avvisi di salvataggio ed eliminazione riusano i testi già presenti nell'app («Salvataggio non riuscito», «L'alimento non è stato salvato. Riprova.»).

| chiave | testo | note |
| --- | --- | --- |
| `review.unavailable.title` | Piatto non disponibile | Titolo della scheda quando il piatto è stato eliminato mentre era aperta o da una notifica vecchia. Max 26 caratteri, max 2 righe a AX3. VoiceOver: letto come intestazione. |
| `review.unavailable.body` | Questo piatto non c'è più nel diario. | Descrizione sotto `review.unavailable.title`, seguita da «Fine». Max 50 caratteri, max 3 righe a AX3. VoiceOver: letto dopo il titolo. |
| `confirm.ingredientsHeader` | Ingredienti | Intestazione della lista ingredienti nella scheda di conferma. Max 16 caratteri, 1 riga fino a AX3. VoiceOver: «Ingredienti, intestazione». |
| `confirm.noIngredients` | Nessun ingrediente leggibile. Descrivi il piatto con «No, c'è qualche problema». | Al posto della lista quando il modello non restituisce ingredienti. Max 90 caratteri, max 4 righe a AX3. VoiceOver: letto come testo della sezione. |
| `confirm.totalsA11y` | Totale {kcal} chilocalorie, proteine {proteine} grammi, carboidrati {carboidrati} grammi, grassi {grassi} grammi | Solo VoiceOver: annunciato quando una modifica dei grammi cambia i totali. Non visibile. |
| `diary.photoRowHint` | Apri la scheda del piatto | Solo VoiceOver: suggerimento delle righe del diario stimate da foto, al posto di «Modifica l'alimento». Non visibile. |
| `confirm.ingredientMacros` | {kcal} kcal · P {proteine} g · C {carboidrati} g · G {grassi} g | Riga sotto i grammi di ogni ingrediente, calcolata dai grammi digitati (stesso formato di numeri dei totali; lettere P/C/G nei colori dei macro come nella scheda di condivisione). Con grammi non validi la riga non compare. Max 38 caratteri, va a capo tra un macro e l'altro fino a AX3. |
| `confirm.ingredientMacrosA11y` | {kcal} chilocalorie, proteine {proteine} grammi, carboidrati {carboidrati} grammi, grassi {grassi} grammi | Solo VoiceOver: aggiunta al valore del campo grammi («Pasta, 120 grammi, 190 chilocalorie, proteine …»); la riga visibile è nascosta a VoiceOver. Non letta se i grammi non sono validi. |
| `export.menu.day` | Tutta la giornata | Voce del menu Condividi in Home e sottotitolo del foglio Esporta. VoiceOver: «Tutta la giornata, pulsante». |
| `export.title` | Esporta | Titolo del foglio opzioni; sottotitolo = «Tutta la giornata» o nome del pasto. VoiceOver: «Esporta, intestazione». |
| `export.level` | Livello | Intestazione della sezione con il selettore segmentato. VoiceOver: «Livello, intestazione». |
| `export.level.simple` | Semplice | Segmento. VoiceOver: «Semplice, pulsante, 1 di 2» (+ «selezionato»). |
| `export.level.detailed` | Dettagliata | Segmento. VoiceOver: «Dettagliata, pulsante, 2 di 2». |
| `export.level.simpleFooter` | Una riga per piatto: porzione, kcal e macro. | Nota sotto il selettore con Semplice, in footnote grigio. Max 50 caratteri. VoiceOver: letta come testo. |
| `export.level.detailedFooter` | Aggiunge gli ingredienti dei piatti fotografati, con i loro valori. | Nota sotto il selettore con Dettagliata, in footnote grigio. Max 70 caratteri. |
| `export.format` | Formato | Intestazione della sezione. VoiceOver: «Formato, intestazione». |
| `export.format.image` | Immagine | Segmento. Un'unica immagine verticale (PNG). VoiceOver: «Immagine, pulsante, 1 di 2». |
| `export.format.pdf` | PDF | Segmento. A4 verticale. VoiceOver: «P D F, pulsante, 2 di 2». |
| `export.preview` | Anteprima | Intestazione della sezione anteprima. |
| `export.previewA11y` | Anteprima: {Immagine \| PDF di {n} pagine}, {livello}, {giornata \| pasto} di {data} | Solo VoiceOver: etichetta unica dell'anteprima (le immagini sono un solo elemento). Data tutta minuscola. Es. «Anteprima: PDF di 2 pagine, dettagliata, giornata di domenica 13 dicembre». |
| `export.loading` | Preparo l'anteprima | Sotto lo spinner mentre l'anteprima si genera (di solito meno di un secondo). VoiceOver: «Preparo l'anteprima, in corso». |
| `export.errorTitle` | Esportazione non riuscita | Titolo dello stato di errore al posto dell'anteprima; il pulsante Condividi resta disattivato. |
| `export.errorBody` | Riprova, oppure scegli l'altro formato. | Descrizione dello stato di errore. Max 50 caratteri. |
| `export.share` | Condividi | Pulsante in alto a destra (icona condivisione); apre il foglio di sistema. Se l'anteprima non è pronta è un pulsante disattivato (VoiceOver «Condividi, pulsante, attenuato»). |
| `export.done` | Fine | Pulsante in alto a sinistra, chiude il foglio. |
| `export.goal` | Obiettivo {goal} kcal | Nell'intestazione del documento, accanto al totale kcal, solo per la giornata intera. |
| `export.columns` | kcal · P · C · G | Etichette delle colonne numeriche, allineate a destra; P/C/G nei colori dei macro. Nell'immagine in cima a ogni pasto, nel PDF in cima alla tabella di ogni pagina. Sotto, la riga del pasto porta i subtotali nelle stesse colonne. Valori in grammi interi. Il documento esportato non è letto da VoiceOver. |
| `export.imageFooter` | steak. · il mio diario delle calorie | Piè di pagina dell'immagine esportata. |
| `export.pdfFooter` | steak. · {data con anno} — Pagina {n} di {totale} | Piè di pagina di ogni pagina PDF: data a sinistra (sempre con l'anno), numero di pagina a destra. |
| `export.omitted` | {n} piatti non inclusi: la stima non è pronta. | Una riga grigia sotto l'intestazione del documento e come nota della sezione Anteprima, solo se ci sono piatti da foto in analisi, non riusciti o in attesa di un dettaglio (esclusi da righe e totali). Singolare: «1 piatto non incluso: la stima non è pronta.» Max 50 caratteri. |
| `export.continued` | {pasto \| piatto} (segue) | PDF: riga in cima alla pagina quando un pasto, o gli ingredienti di un piatto, continuano dalla pagina prima. Senza numeri. Es. «Pranzo (segue)». |
| `export.pdfTotals` | {kcal} kcal · obiettivo {goal} · P {p} g · C {c} g · G {g} g | PDF: riga unica sotto la data, kcal in grassetto. «· obiettivo …» solo per la giornata intera. |
| `export.fileName` | Steak {gg-mm-aaaa}[ {pasto}].{png \| pdf} | Nome del file condiviso, es. «Steak 13-12-2026.pdf», «Steak 13-12-2026 Cena.png». |
| `error.unreachable` | Il server non risponde. Controlla che sia acceso e che l'URL base sia giusto, poi riprova. | Errore quando l'indirizzo del provider non risponde (server locale spento, host inesistente), dopo i tentativi automatici; abbinato a `error.retry` e `error.openSettings`. Max 95 caratteri, max 3 righe a AX3. |
| `confirm.revisionFailed` | Stima non aggiornata. {errore} | Nota rossa sotto il riepilogo della scheda di conferma quando una correzione non è andata a buon fine: la stima precedente resta da confermare. `{errore}` è il testo `error.*`. VoiceOver: letto come testo. |
| `analyzing.body` | Ti avviso appena la stima è pronta. | Accanto allo spinner nella scheda del piatto in analisi o in coda; il titolo dice già lo stato. Max 40 caratteri. |
| `questions.answerA11y` | Risposta | Solo VoiceOver: etichetta del campo `questions.freeTextPlaceholder`. |
| `confirm.correctionA11y` | Esempio: era pollo, non maiale | Solo VoiceOver: etichetta del campo `confirm.correctionPlaceholder`. |
| `context.detailA11y` | Aggiungi un dettaglio | Solo VoiceOver: etichetta del campo `context.detailPlaceholder`, anche quando è compilato. |
| `error.settings.urlMissing` | Inserisci l'URL base del server. | Sotto il campo «URL base», dopo che lo si lascia o si preme Invio. Insieme a `settings.insecureURL`. |
| `error.settings.urlInvalid` | L'URL base non è valido. Deve iniziare con https:// o http://. | Sotto il campo «URL base», stessi tempi. Max 70 caratteri. |
| `error.settings.model` | Inserisci il nome del modello. | Sotto il campo «Nome modello», dopo che lo si lascia o si preme Fine. |
| `error.settings.key` | Inserisci la chiave API per usare Anthropic. | Sotto il campo chiave (Anthropic), dopo che lo si lascia vuoto o si prova a salvare. |
| `error.settings.keySave` | La chiave non è stata salvata. Riprova. | Sotto il campo chiave quando il portachiavi rifiuta il salvataggio. |
| `settings.fieldHeaders` | URL base · Nome modello · Chiave API | Intestazioni di sezione sopra i campi «Compatibile OpenAI»: etichette sempre visibili, anche a campo compilato. La sezione Provider non ha intestazione. |
