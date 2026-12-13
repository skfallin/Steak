import Foundation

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
            print("Toast checks passed: replacement, stale timer, single undo, no-undo toast.")
        }
    }
}
