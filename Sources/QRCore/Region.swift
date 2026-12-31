import CoreGraphics

/// Области и углы - в долях картинки, начало координат слева внизу.
extension ScannedCode {
    public var bounds: CGRect {
        let xs = corners.map(\.x), ys = corners.map(\.y)
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return .zero }
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// Та же наклейка, а не второй такой же код в другом месте.
    public func samePlace(as other: ScannedCode) -> Bool {
        let (a, b) = (bounds, other.bounds)
        return payload == other.payload
            && abs(a.midX - b.midX) < max(a.width, b.width) && abs(a.midY - b.midY) < max(a.height, b.height)
    }
}

/// `base` плюс те из `extra`, которых там ещё нет. Одинаковые значения в разных местах остаются оба.
public func merge(_ base: [ScannedCode], _ extra: [ScannedCode]) -> [ScannedCode] {
    extra.reduce(into: base) { result, code in
        if !result.contains(where: code.samePlace) { result.append(code) }
    }
}

/// Тщательный поиск в части картинки: вырезаем и увеличиваем, так читаются мелкие коды.
public func decodeRegion(_ image: CGImage, _ region: CGRect) -> [ScannedCode] {
    agreed(passes(image, region))
}

private func passes(_ image: CGImage, _ region: CGRect) -> [[ScannedCode]] {
    let (W, H) = (CGFloat(image.width), CGFloat(image.height))
    let area = region.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    // cropping считает сверху
    let pixels = CGRect(x: area.minX * W, y: (1 - area.maxY) * H, width: area.width * W, height: area.height * H).integral
    guard !area.isEmpty, let crop = image.cropping(to: pixels) else { return [] }
    let (w, h) = (CGFloat(crop.width), CGFloat(crop.height))
    let bottom = H - pixels.minY - h

    var found: [[ScannedCode]] = []
    var scales: [CGFloat] = []
    for side in [600, 1200, 2000] as [CGFloat] {
        let k = min(max(side / max(w, h), 1), 8)
        if !scales.contains(k) { scales.append(k) }
    }
    for k in scales {
        // белое поле вокруг: коду нужна "тихая зона", а выделяют часто впритык
        let pad: CGFloat = 40
        let size = CGSize(width: w * k + 2 * pad, height: h * k + 2 * pad)
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))
        context.interpolationQuality = .high
        context.draw(crop, in: CGRect(x: pad, y: pad, width: w * k, height: h * k))
        guard let scaled = context.makeImage() else { continue }
        let codes = decodeCodes(scaled).map { code in
            ScannedCode(payload: code.payload, symbology: code.symbology, corners: code.corners.map {
                CGPoint(x: (($0.x * size.width - pad) / k + pixels.minX) / W,
                        y: (($0.y * size.height - pad) / k + bottom) / H)
            })
        }
        found.append(codes)
    }
    return found
}

/// Вся картинка целиком и по перекрывающимся четвертям - для стоп-кадра.
public func decodeThoroughly(_ image: CGImage) -> [ScannedCode] {
    // целая картинка с белым полем: широкий штрихкод в четверти не помещается
    var found = [decodeCodes(image)] + passes(image, CGRect(x: 0, y: 0, width: 1, height: 1))
    for x in [0, 0.25, 0.5] as [CGFloat] {
        for y in [0, 0.25, 0.5] as [CGFloat] {
            found += passes(image, CGRect(x: x, y: y, width: 0.5, height: 0.5))
        }
    }
    return agreed(found)
}
