import AppKit
import QRCore
import SwiftUI

struct ResultView: View {
    let raw: String
    var symbology: String?
    @State private var reveal = false
    @State private var status = ""
    @State private var busy = false

    private var payload: Payload { .parse(raw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            details
            VStack(alignment: .leading, spacing: 6) {
                actions
                Button("Скопировать") { copy(raw, concealed: payload.isSecret) }
            }
            .controlSize(.large)
            if !status.isEmpty { Text(status).foregroundStyle(.secondary).textSelection(.enabled) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: String {
        switch payload {
        case .wifi: "Сеть Wi-Fi"
        case .web: "Ссылка"
        case .otp: "Ключ двухфакторной аутентификации"
        case .passkey: "Passkey (FIDO)"
        case .matter: "Код сопряжения Matter"
        case .link(let url): "Ссылка \(url.scheme ?? "")"
        case .contact: "Контакт (vCard)"
        case .marking: "Маркировка товара"
        case .text: ["EAN13", "EAN8", "UPCE", "Code128", "Code39", "Code93", "ITF14"].contains(symbology ?? "")
            ? "Штрихкод" : "Текст"
        }
    }

    @ViewBuilder private var details: some View {
        switch payload {
        case .wifi(let w):
            Grid(alignment: .leading) {
                GridRow { Text("Имя"); Text(w.ssid).textSelection(.enabled) }
                if !w.password.isEmpty {
                    GridRow {
                        Text("Пароль")
                        HStack {
                            Text(reveal ? w.password : "••••••••").textSelection(.enabled)
                            Button(reveal ? "Скрыть" : "Показать") { reveal.toggle() }.buttonStyle(.link)
                        }
                    }
                }
                GridRow { Text("Защита"); Text(w.security.isEmpty ? "не указана" : w.security) }
            }
        case .web(let url):
            // хост крупно: видно, куда на самом деле ведёт ссылка
            Text(url.host() ?? "").font(.title2).bold()
            value
        case .passkey:
            Text("Такой код предназначен для телефона, на котором лежит passkey: наведите на него камеру телефона. Mac не может сам подтвердить вход по чужому QR.")
                .fixedSize(horizontal: false, vertical: true)
        case .matter:
            Text("Устройство добавляется в приложении Дом на iPhone.")
        default:
            if payload.isSecret && !reveal {
                Button("Показать значение") { reveal = true }.buttonStyle(.link)
            } else {
                value
            }
        }
    }

    private var value: some View {
        ScrollView {
            Text(raw).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 90)
        .fixedSize(horizontal: false, vertical: raw.count < 200)
    }

    @ViewBuilder private var actions: some View {
        switch payload {
        case .wifi(let w):
            Button("Подключиться") {
                busy = true
                status = "Подключаюсь..."
                Task {
                    status = await WiFiJoin.join(w).message
                    busy = false
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(busy)
            if !w.password.isEmpty {
                Button("Скопировать пароль") { copy(w.password, concealed: true) }
            }
        case .web(let url), .link(let url), .otp(let url):
            openButton(url)
        case .passkey, .matter:
            // открывается, только если в системе есть обработчик
            if let url = URL(string: raw) { openButton(url) }
        case .contact:
            Button("Открыть в Контактах") { openContact() }
        case .text, .marking:
            EmptyView()
        }
    }

    @ViewBuilder private func openButton(_ url: URL) -> some View {
        if let app = NSWorkspace.shared.urlForApplication(toOpen: url) {
            Button("Открыть в \(app.deletingPathExtension().lastPathComponent)") {
                if !NSWorkspace.shared.open(url) { status = "Не удалось открыть." }
            }
        }
    }

    private func copy(_ text: String, concealed: Bool) {
        let board = NSPasteboard.general
        board.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // менеджеры буфера не сохраняют помеченное так значение
        if concealed { item.setString("", forType: .init("org.nspasteboard.ConcealedType")) }
        board.writeObjects([item])
        status = "Скопировано."
    }

    private func openContact() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("qrcam-contact.vcf")
        do {
            try Data(raw.utf8).write(to: file)
            NSWorkspace.shared.open(file)
        } catch {
            status = error.localizedDescription
        }
    }
}
