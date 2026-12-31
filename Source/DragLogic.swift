import Foundation

// No pasteboard contents are passed to this state machine.
struct DragGate {
    private var idleRevision: Int
    private var pressed = false
    private var cancelled = false
    private(set) var active = false

    init(revision: Int) { idleRevision = revision }

    mutating func update(down: Bool, revision: Int, hasTypes: Bool, escape: Bool) -> Bool {
        guard down else {
            idleRevision = revision
            pressed = false
            cancelled = false
            active = false
            return false
        }
        if !pressed { pressed = true }
        if escape { cancelled = true; active = false }
        if !cancelled && revision != idleRevision && hasTypes { active = true }
        return active
    }
}

struct HoverDelay<T: Equatable> {
    private var candidate: T?
    private var since: TimeInterval = 0
    private var fired = false

    mutating func reset() { candidate = nil; fired = false }

    mutating func update(_ target: T?, now: TimeInterval, delay: TimeInterval) -> T? {
        guard let target else { reset(); return nil }
        if candidate != target {
            candidate = target
            since = now
            fired = false
        }
        guard !fired, now - since >= delay else { return nil }
        fired = true
        return target
    }
}
