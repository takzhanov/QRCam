import AppKit
import QRCore
import SwiftUI

struct ContentView: View {
    @ObservedObject var camera: Camera
    @ObservedObject var model: Model

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 10) {
                VideoView(camera: camera, video: model.video, model: model)
                Controls(camera: camera, video: model.video, model: model)
            }
            .padding(12)
            Divider()
            sidebar.frame(width: 320)
        }
        .frame(minWidth: 860, minHeight: 500)
        .background(Color(.windowBackgroundColor))
        .onAppear { camera.onFrame = model.live }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.list.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "qrcode.viewfinder").font(.system(size: 44))
                    Text("Покажите код камере")
                    Text("QR, DataMatrix или штрихкод").font(.caption)
                    Text("Не читается? Обведите его мышью.").font(.caption)
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Найдено: \(model.list.items.count)")
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(.horizontal, 14).padding(.top, 10)
                ScrollView {
                    VStack(spacing: 2) { ForEach(model.list.items, id: \.self, content: row) }.padding(8)
                }
                .frame(height: min(CGFloat(model.list.items.count) * 58 + 16, 250))
                Divider()
                if let code = model.list.selected {
                    ScrollView { ResultView(raw: code, symbology: model.symbology[code]).id(code).padding(14) }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func row(_ value: String) -> some View {
        let selected = value == model.list.selected
        let color = Color(selected ? .systemGreen : .systemYellow)
        let count = model.copies[value] ?? 1
        return Button { model.select(value) } label: {
            HStack(spacing: 10) {
                Text("\(model.list.number(of: value) ?? 0)")
                    .bold()
                    .foregroundStyle(.black)
                    .frame(width: 24, height: 24)
                    .background(color, in: RoundedRectangle(cornerRadius: 5))
                // вырезанный код: видно, какой это на предмете, даже когда предмет убрали
                Group {
                    if let image = model.thumbnails[value] {
                        Image(decorative: image, scale: 1).resizable().scaledToFit()
                    } else {
                        Image(systemName: "qrcode").foregroundStyle(.secondary)
                    }
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading) {
                    Text(Payload.parse(value).summary(value)).lineLimit(1)
                    Text([model.symbology[value], count > 1 ? "\(count) одинаковых" : nil,
                          model.onStill?.contains(value) == false ? "нет на этом кадре" : nil]
                        .compactMap { $0 }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(6)
            .background(selected ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { Button("Убрать из списка") { model.remove(value) } }
    }
}

struct VideoView: View {
    @ObservedObject var camera: Camera
    @ObservedObject var video: Model.Video
    let model: Model

    var body: some View {
        ZStack {
            Color.black
            FrameView(image: video.frame?.image, marks: marks, failedRegion: video.failedRegion,
                      select: model.select, dragStarted: model.freeze, dragged: model.read)
            if let problem = camera.problem, video.frame == nil {
                Text(problem).foregroundStyle(.white).padding()
            }
        }
        .overlay(alignment: .topLeading) {
            if video.frozen {
                badge(video.searching ? "Стоп-кадр, ищу ещё коды..." : "Стоп-кадр", icon: "pause.fill")
            }
        }
        .overlay(alignment: .bottom) {
            if let message = video.message {
                badge(message, icon: video.failedRegion == nil ? "info.circle" : "exclamationmark.triangle")
            } else if video.frozen {
                badge("Обведите мышью код, чтобы прочитать именно его", icon: "rectangle.dashed")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func badge(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .padding(10)
            .allowsHitTesting(false)
    }

    private var marks: [Mark] {
        (video.frame?.codes ?? []).compactMap { code in
            model.list.number(of: code.payload).map {
                Mark(code: code, number: $0, selected: code.payload == model.list.selected)
            }
        }
    }
}

struct Controls: View {
    @ObservedObject var camera: Camera
    @ObservedObject var video: Model.Video
    @ObservedObject var model: Model

    var body: some View {
        HStack {
            Button { model.toggleFreeze() } label: {
                Label(video.frozen ? "Продолжить" : "Стоп-кадр", systemImage: video.frozen ? "play.fill" : "pause.fill")
                    .frame(minWidth: 110)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.space, modifiers: [])
            .help("Пробел")
            Button { fromClipboard() } label: { Label("Из буфера", systemImage: "doc.on.clipboard") }
                .keyboardShortcut("v")
                .help("Прочитать коды с картинки в буфере, Cmd+V")
            Button { model.clear() } label: { Label("Очистить", systemImage: "trash") }
                .keyboardShortcut(.cancelAction)
                .help("Esc")
            Spacer()
            if camera.devices.count > 1 {
                Picker("Камера", selection: $camera.deviceID) {
                    ForEach(camera.devices, id: \.uniqueID) { Text($0.localizedName).tag($0.uniqueID) }
                }
                .frame(maxWidth: 240)
            }
        }
        .controlSize(.large)
    }

    private func fromClipboard() {
        guard let image = NSImage(pasteboard: .general)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return NSSound.beep()
        }
        model.show(image)
    }
}
