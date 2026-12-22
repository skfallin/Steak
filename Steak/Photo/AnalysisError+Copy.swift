import Foundation

extension AnalysisError {
    /// `error.*` texts of the copy deck.
    var userMessage: String {
        switch self {
        case .invalidKey: "La chiave API non è valida. Controllala o sostituiscila in Impostazioni."
        case .rateLimited: "Hai raggiunto il limite di richieste del provider. Attendi qualche minuto e riprova."
        case .billing: "Crediti esauriti o fatturazione non attiva sul provider. Verifica il conto del provider e riprova."
        case .server: "Il provider ha riscontrato un errore temporaneo. Riprova tra poco."
        case .timeout: "L'analisi ha impiegato troppo tempo. Controlla la connessione e riprova."
        case .offline: "Nessuna connessione. L'analisi resta in coda e ripartirà appena torni online."
        case .localNetworkDenied: "Permesso di rete locale negato. Attivalo per Steak nelle Impostazioni di iOS per usare il server locale."
        case .refused: "Il modello non ha potuto analizzare questa foto. Scatta un'altra foto più chiara o inserisci il piatto a mano."
        case .truncated: "La risposta del modello è arrivata incompleta. Riprova tra poco."
        case .notFood(let reason): "Non sembra un piatto: \(reason). Elimina questa voce e riprova con un'altra foto."
        case .invalidResponse: "Risposta del modello non leggibile. Riprova oppure cambia modello in Impostazioni."
        case .unreachable: "Il server non risponde. Controlla che sia acceso e che l'URL base sia giusto, poi riprova."
        case .notConfigured: "Configura un provider AI in Impostazioni per analizzare le foto dei piatti."
        }
    }
}
