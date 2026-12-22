import Foundation

@MainActor var expireCenter = ToastCenter()

final class Counter: @unchecked Sendable {
    private(set) var hits: [String] = []
    func hit(_ name: String) { hits.append(name) }
}

@main
struct ToastChecks {
    static func main() async {
        await MainActor.run {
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
        }

        // onExpire: fires once on timeout, replacement or dismiss; never after undo.
        let expired = Counter()
        await MainActor.run {
            let center = ToastCenter()
            center.show("Eliminato", undo: {}, duration: .milliseconds(50), onExpire: { expired.hit("timeout") })
            precondition(expired.hits.isEmpty, "non prima della durata")
            expireCenter = center
        }
        try? await Task.sleep(for: .milliseconds(300))
        await MainActor.run {
            precondition(expired.hits == ["timeout"] && expireCenter.current == nil, "scatta alla scadenza")
            expireCenter.dismiss(id: UUID())
            if let id = expireCenter.current?.id { expireCenter.dismiss(id: id) }
            expireCenter.undo()
            precondition(expired.hits == ["timeout"], "una volta sola")

            let center = ToastCenter()
            center.show("A", undo: {}, duration: .seconds(60), onExpire: { expired.hit("A") })
            center.show("B", undo: {}, duration: .seconds(60), onExpire: { expired.hit("B") })
            precondition(expired.hits == ["timeout", "A"], "il secondo toast fa scadere il primo")
            center.dismiss(id: center.current!.id)
            center.dismiss(id: UUID())
            precondition(expired.hits == ["timeout", "A", "B"], "dismiss fa scadere il toast corrente, una volta")

            var undone = 0
            center.show("C", undo: { undone += 1 }, duration: .seconds(60), onExpire: { expired.hit("C") })
            center.undo()
            precondition(undone == 1 && expired.hits == ["timeout", "A", "B"], "undo non fa scadere")
            center.show("D", duration: .seconds(60))
            precondition(expired.hits == ["timeout", "A", "B"], "dopo undo niente scadenza al toast successivo")
            print("Toast checks passed: replacement, stale timer, single undo, no-undo toast, onExpire.")
        }
    }
}
