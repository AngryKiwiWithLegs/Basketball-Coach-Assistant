/// Undo and redo for a value: each entry is the whole value as it was before a change.
struct History<Value: Equatable> {
    private(set) var past: [Value] = []
    private(set) var future: [Value] = []

    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }

    mutating func record(_ old: Value, replacedBy new: Value) {
        guard old != new else { return }
        past.append(old)
        if past.count > 100 { past.removeFirst() }
        future = []
    }

    mutating func undo(from current: Value) -> Value? {
        guard let value = past.popLast() else { return nil }
        future.append(current)
        return value
    }

    mutating func redo(from current: Value) -> Value? {
        guard let value = future.popLast() else { return nil }
        past.append(current)
        return value
    }
}
