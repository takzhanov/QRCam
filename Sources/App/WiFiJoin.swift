import CoreWLAN
import Foundation
import QRCore

/// Подключение через networksetup: удачная сеть остаётся в известных, разрешение на геолокацию не нужно.
/// Пароль на время вызова виден в списке процессов этого Mac.
enum WiFiJoin {
    static func join(_ wifi: WiFi) async -> (ok: Bool, message: String) {
        guard let device = CWWiFiClient.shared().interface()?.interfaceName else {
            return (false, "Wi-Fi адаптер не найден.")
        }
        return await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
            process.arguments = ["-setairportnetwork", device, wifi.ssid]
                + (wifi.password.isEmpty ? [] : [wifi.password])
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            do { try process.run() } catch { return (false, error.localizedDescription) }
            let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            process.waitUntilExit()
            // networksetup возвращает 0 и при неудаче; успех - пустой вывод
            if process.terminationStatus == 0 && text.isEmpty { return (true, "Подключено к \(wifi.ssid).") }
            return (false, text.isEmpty ? "Не удалось подключиться." : text)
        }.value
    }
}
