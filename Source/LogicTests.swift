import Foundation

@main struct Tests {
    static func main() {
        var gate = DragGate(revision: 7)
        precondition(!gate.update(down: false, revision: 7, hasTypes: true, escape: false))
        // A held button, window drag, or text selection with stale pasteboard data is not enough.
        precondition(!gate.update(down: true, revision: 7, hasTypes: true, escape: false))
        precondition(!gate.update(down: true, revision: 8, hasTypes: false, escape: false))
        precondition(gate.update(down: true, revision: 8, hasTypes: true, escape: false))
        precondition(!gate.update(down: true, revision: 8, hasTypes: true, escape: true))
        precondition(!gate.update(down: true, revision: 9, hasTypes: true, escape: false))
        precondition(!gate.update(down: false, revision: 9, hasTypes: true, escape: false))
        precondition(!gate.update(down: true, revision: 9, hasTypes: true, escape: false))
        precondition(gate.update(down: true, revision: 10, hasTypes: true, escape: false))
        precondition(!gate.update(down: false, revision: 10, hasTypes: true, escape: false))

        var hover = HoverDelay<String>()
        precondition(hover.update("A", now: 0, delay: 0.18) == nil)
        precondition(hover.update("A", now: 0.17, delay: 0.18) == nil)
        precondition(hover.update("B", now: 0.175, delay: 0.18) == nil)
        precondition(hover.update("B", now: 0.30, delay: 0.18) == nil)
        precondition(hover.update("B", now: 0.36, delay: 0.18) == "B")
        precondition(hover.update("B", now: 0.50, delay: 0.18) == nil)
        precondition(hover.update(nil, now: 0.51, delay: 0.18) == nil)
        precondition(hover.update("B", now: 0.52, delay: 0.18) == nil)
        hover.reset() // Release, Escape, pause, or permission loss cancels pending activation.
        precondition(hover.update("B", now: 1, delay: 0.18) == nil)
        precondition(hover.update("B", now: 1.19, delay: 0.18) == "B")
        print("PASS: drag detection, stale data, cancellation, release, target crossing, delay and one-shot activation")
    }
}
