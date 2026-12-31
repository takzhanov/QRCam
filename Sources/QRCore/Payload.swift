import Foundation

public struct WiFi: Equatable {
    public let ssid: String
    public let password: String
    /// WPA, WEP, nopass... как записано в коде; пусто - не указано.
    public let security: String
    public let hidden: Bool
}

/// Что прочитано из QR. Новый тип: case здесь, разбор в `parse`, поля и действия в интерфейсе.
public enum Payload: Equatable {
    case wifi(WiFi)
    case web(URL)
    case otp(URL)      // otpauth:// - секрет 2FA
    case passkey       // FIDO:/ - вход по passkey с другого устройства
    case matter        // MT: - код сопряжения Matter
    case link(URL)     // прочие схемы: mailto, tel, deep link
    case contact       // vCard
    case marking       // маркировка товара (GS1: GTIN и серийный номер)
    case text

    public static func parse(_ raw: String) -> Payload {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = s.uppercased()
        if upper.hasPrefix("WIFI:") { return parseWiFi(String(s.dropFirst(5))).map(Payload.wifi) ?? .text }
        if upper.hasPrefix("FIDO:/") { return .passkey }
        if upper.hasPrefix("MT:") { return .matter }
        if upper.hasPrefix("BEGIN:VCARD") { return .contact }
        if s.range(of: #"^01\d{14}21"#, options: .regularExpression) != nil { return .marking }
        guard !s.contains(where: \.isWhitespace),
              let url = URL(string: s, encodingInvalidCharacters: true),
              let scheme = url.scheme?.lowercased() else { return .text }
        switch scheme {
        case "http", "https": return url.host() == nil ? .text : .web(url)
        case "otpauth", "otpauth-migration": return .otp(url)
        default: return .link(url)
        }
    }

    /// Короткая подпись для списка, без секретов.
    public func summary(_ raw: String) -> String {
        switch self {
        case .wifi(let w): "Wi-Fi: \(w.ssid)"
        case .web(let url): url.host() ?? raw
        case .otp: "Ключ 2FA"
        case .passkey: "Passkey"
        case .matter: "Matter"
        case .link(let url): "Ссылка \(url.scheme ?? "")"
        case .contact: "Контакт"
        case .marking: "GTIN \(raw.dropFirst(2).prefix(14))"
        case .text: String(raw.prefix(60)).replacingOccurrences(of: "\n", with: " ")
        }
    }

    /// Секретное значение: не показывать открыто и помечать в буфере как скрытое.
    public var isSecret: Bool {
        switch self {
        case .wifi(let w): return !w.password.isEmpty
        case .otp, .passkey, .matter: return true
        default: return false
        }
    }

    /// `T:WPA;S:name;P:pass;H:true;;` - спецсимволы экранированы обратной косой.
    private static func parseWiFi(_ body: String) -> WiFi? {
        var fields: [String: String] = [:]
        var current = ""
        var escaped = false
        func flush() {
            if let colon = current.firstIndex(of: ":") {
                fields[current[..<colon].uppercased()] = String(current[current.index(after: colon)...])
            }
            current = ""
        }
        for c in body {
            if escaped { current.append(c); escaped = false }
            else if c == "\\" { escaped = true }
            else if c == ";" { flush() }
            else { current.append(c) }
        }
        flush()
        guard let ssid = fields["S"], !ssid.isEmpty else { return nil }
        return WiFi(ssid: ssid, password: fields["P"] ?? "", security: fields["T"] ?? "",
                    hidden: fields["H"]?.lowercased() == "true")
    }
}
