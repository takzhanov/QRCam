import Foundation

/// Значения кодов того, что сейчас перед камерой. Номер кода = место в списке.
/// Список заменяется, только если ни одного прежнего кода не видно дольше `memory`:
/// мелкие коды распознаются не в каждом кадре.
public struct CodeList: Equatable {
    public static let memory: TimeInterval = 1.5

    public private(set) var items: [String] = []
    public var selected: String?
    /// Когда в последний раз видели код из списка, с точностью до четверти секунды.
    private var seen = Date.distantPast

    public init() {}

    /// true - появилось новое значение.
    @discardableResult
    public mutating func add(_ frame: [String], at now: Date = Date()) -> Bool {
        var unique: [String] = []
        for value in frame where !unique.contains(value) { unique.append(value) }
        guard !unique.isEmpty else { return false }
        if unique.contains(where: items.contains) {
            // не на каждом кадре: каждое изменение списка перерисовывает панель
            if now.timeIntervalSince(seen) > 0.25 { seen = now }
        } else if now.timeIntervalSince(seen) > Self.memory {
            items = [] // другой предмет
            seen = now
        }
        let new = unique.filter { !items.contains($0) }
        items += new
        if selected.map(items.contains) != true { selected = items.first }
        return !new.isEmpty
    }

    /// Добавить, не заменяя список: стоп-кадр и выделенная область.
    public mutating func insert(_ values: [String]) {
        for value in values where !items.contains(value) { items.append(value) }
        if selected == nil { selected = items.first }
    }

    public mutating func remove(_ value: String) {
        items.removeAll { $0 == value }
        if selected == value { selected = items.first }
    }

    public func number(of value: String) -> Int? {
        items.firstIndex(of: value).map { $0 + 1 }
    }
}
