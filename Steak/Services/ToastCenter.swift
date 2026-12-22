import Foundation
import Observation

enum ToastStyle: Equatable {
    case success, warning
}

struct Toast: Identifiable, Equatable {
    let id: UUID
    let message: String
    let style: ToastStyle
    let hasUndo: Bool
}

/// One toast at a time: a new one replaces the current toast and its undo.
/// `onExpire` runs once when the toast times out, is dismissed or is replaced, never after undo.
@MainActor @Observable
final class ToastCenter {
    private(set) var current: Toast?
    private var undoAction: (() -> Void)?
    private var expireAction: (() -> Void)?
    private var timer: Task<Void, Never>?

    func show(_ message: String, style: ToastStyle = .success, undo: (() -> Void)? = nil, duration: Duration = .seconds(4.5), onExpire: (() -> Void)? = nil) {
        clear()
        let toast = Toast(id: UUID(), message: message, style: style, hasUndo: undo != nil)
        current = toast
        undoAction = undo
        expireAction = onExpire
        timer = Task { [weak self] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self?.dismiss(id: toast.id)
        }
    }

    /// Runs the current toast's undo once and closes the toast.
    func undo() {
        let action = undoAction
        expireAction = nil
        clear()
        action?()
    }

    /// Closes the toast only if it is still the one the caller saw.
    func dismiss(id: UUID) {
        guard current?.id == id else { return }
        clear()
    }

    private func clear() {
        timer?.cancel()
        timer = nil
        current = nil
        undoAction = nil
        let expire = expireAction
        expireAction = nil
        expire?()
    }
}
