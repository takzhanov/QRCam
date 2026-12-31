import Foundation

/// У двумерных кодов сильная коррекция ошибок. У штрихкодов - только контрольная цифра, и по смазанной
/// картинке Vision уверенно читает разную чепуху. Поэтому штрихкод принимается, когда чтения совпали.
extension ScannedCode {
    public var isLinear: Bool {
        !["QR", "MicroQR", "DataMatrix", "Aztec", "PDF417", "MicroPDF417"].contains(symbology)
    }

    /// Заведомый мусор: в штрихкоде короче 4 знаков или с управляющими символами (кроме разделителя GS1).
    var isPlausible: Bool {
        !isLinear || (payload.count >= 4 && !payload.unicodeScalars.contains { $0.value < 0x20 && $0.value != 0x1D })
    }
}

/// Несколько проходов по одной картинке: штрихкоду нужно совпадение хотя бы двух.
func agreed(_ passes: [[ScannedCode]]) -> [ScannedCode] {
    let needed = min(2, passes.count)
    return passes.reduce([]) { merge($0, $1) }.filter { code in
        !code.isLinear || passes.filter { $0.contains { $0.payload == code.payload } }.count >= needed
    }
}

/// Живая картинка: штрихкод проходит после `needed` кадров с одним значением без долгих перерывов.
public struct Confirmation {
    public static let needed = 5
    public static let gap: TimeInterval = 0.7

    private var reads: [String: (count: Int, seen: Date)] = [:]

    public init() {}

    public mutating func filter(_ frame: [ScannedCode], at now: Date = Date()) -> [ScannedCode] {
        for payload in Set(frame.filter(\.isLinear).map(\.payload)) {
            var read = reads[payload] ?? (0, now)
            // подтверждённое остаётся подтверждённым
            if read.count < Self.needed && now.timeIntervalSince(read.seen) > Self.gap { read.count = 0 }
            reads[payload] = (read.count + 1, now)
        }
        return frame.filter { !$0.isLinear || (reads[$0.payload]?.count ?? 0) >= Self.needed }
    }
}
