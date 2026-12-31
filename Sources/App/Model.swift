import AppKit
import QRCore

/// Что на экране и что найдено.
final class Model: ObservableObject {
    @Published var list = CodeList()
    /// Сколько одинаковых кодов с этим значением видели одновременно.
    @Published private(set) var copies: [String: Int] = [:]
    /// Тип кода (QR, DataMatrix...) и его вырезанная картинка по значению.
    private(set) var symbology: [String: String] = [:]
    private(set) var thumbnails: [String: CGImage] = [:]
    let video = Video()
    /// Что есть на стоп-кадре; nil - картинка живая.
    @Published private(set) var onStill: Set<String>?
    private var confirmation = Confirmation()

    /// Картинка меняется десятки раз в секунду, поэтому отдельно: боковая панель не перерисовывается с каждым кадром.
    final class Video: ObservableObject {
        @Published var frame: Frame?
        @Published var frozen = false
        @Published var searching = false
        @Published var message: String?
        /// Выделенная область, в которой ничего не прочиталось.
        @Published var failedRegion: CGRect?
    }

    /// Мелкие коды распознаются не в каждом кадре: каждый держится ещё немного на своём месте.
    private var recent: [(code: ScannedCode, seen: Date)] = []

    func live(_ frame: Frame) {
        guard !video.frozen else { return }
        let now = Date()
        let frame = Frame(image: frame.image, codes: confirmation.filter(frame.codes, at: now))
        recent = recent.filter { old in
            now.timeIntervalSince(old.seen) < 0.6 && !frame.codes.contains(where: old.code.samePlace)
        }
        let codes = frame.codes + recent.map(\.code)
        recent += frame.codes.map { ($0, now) }
        video.frame = Frame(image: frame.image, codes: codes)

        remember(codes, in: frame.image)
        var next = list
        if next.add(frame.codes.map(\.payload), at: now) { NSSound(named: "Tink")?.play() }
        if next != list { list = next }
    }

    private func remember(_ codes: [ScannedCode], in image: CGImage) {
        for code in codes {
            symbology[code.payload] = code.symbology
            let thumbnail = Self.cut(code, from: image)
            if (thumbnail?.width ?? 0) > (thumbnails[code.payload]?.width ?? 0) * 5 / 4 {
                thumbnails[code.payload] = thumbnail
            }
        }
        for (payload, same) in Dictionary(grouping: codes, by: \.payload) where same.count > copies[payload, default: 0] {
            copies[payload] = same.count
        }
    }

    /// Копия куска кадра, чтобы не держать в памяти весь кадр.
    private static func cut(_ code: ScannedCode, from image: CGImage) -> CGImage? {
        let (w, h) = (CGFloat(image.width), CGFloat(image.height))
        let box = code.bounds.insetBy(dx: -code.bounds.width * 0.1, dy: -code.bounds.height * 0.1)
        let pixels = CGRect(x: box.minX * w, y: (1 - box.maxY) * h, width: box.width * w, height: box.height * h).integral
        guard let crop = image.cropping(to: pixels),
              let context = CGContext(data: nil, width: crop.width, height: crop.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
        return context.makeImage()
    }

    func toggleFreeze() {
        if video.frozen { resume() } else { freeze() }
    }

    /// Остановить картинку и спокойно поискать на ней ещё раз, тщательнее.
    func freeze() {
        guard !video.frozen, let frame = video.frame else { return }
        video.frozen = true
        video.searching = true
        onStill = Set(frame.codes.map(\.payload))
        DispatchQueue.global(qos: .userInitiated).async {
            let found = decodeThoroughly(frame.image)
            DispatchQueue.main.async {
                guard self.video.frozen, let current = self.video.frame, current.image === frame.image else { return }
                self.video.searching = false
                self.add(merge(found, current.codes), in: frame.image)
            }
        }
    }

    private func add(_ codes: [ScannedCode], in image: CGImage) {
        remember(codes, in: image)
        var next = list
        next.insert(codes.map(\.payload))
        if next != list { list = next }
        video.frame = Frame(image: image, codes: codes)
        onStill = Set(codes.map(\.payload))
    }

    /// Убрать ошибочно прочитанное.
    func remove(_ payload: String) {
        list.remove(payload)
        video.frame = video.frame.map { Frame(image: $0.image, codes: $0.codes.filter { $0.payload != payload }) }
        recent.removeAll { $0.code.payload == payload }
        copies[payload] = nil
        thumbnails[payload] = nil
    }

    /// Прочитать код в области, выделенной мышью.
    func read(_ region: CGRect) {
        guard video.frozen, let frame = video.frame else { return }
        video.message = nil
        video.failedRegion = nil
        let found = decodeRegion(frame.image, region)
        guard let first = found.first else {
            video.failedRegion = region
            video.message = "В выделенной области код не читается. Поднесите его ближе и сделайте новый стоп-кадр."
            return
        }
        let known = list.items.contains(first.payload)
        add(merge(frame.codes, found), in: frame.image)
        list.selected = first.payload
        let number = list.number(of: first.payload) ?? 0
        video.message = known ? "Это код №\(number), он уже прочитан" : "Прочитан новый код №\(number)"
    }

    func select(_ payload: String) {
        video.message = nil
        video.failedRegion = nil
        list.selected = payload
    }

    func resume() {
        recent = []
        onStill = nil
        video.frozen = false
        video.searching = false
        video.message = nil
        video.failedRegion = nil
    }

    func clear() {
        resume()
        list = CodeList()
        confirmation = Confirmation()
        copies = [:]
        symbology = [:]
        thumbnails = [:]
    }

    /// Показать неподвижную картинку; коды, не найденные сразу, можно выделить мышью.
    func show(_ image: CGImage) {
        clear()
        video.frozen = true
        add(decodeThoroughly(image), in: image)
        if list.items.isEmpty { video.message = "Коды не найдены. Выделите мышью область с кодом." }
    }
}
