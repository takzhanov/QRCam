import CoreImage
import Vision

/// Найденный код. Углы по кругу, в долях картинки, начало координат - левый нижний угол (как в Vision).
public struct ScannedCode: Equatable {
    public let payload: String
    /// "QR", "DataMatrix", "EAN13"...
    public let symbology: String
    public let corners: [CGPoint]

    public init(payload: String, symbology: String, corners: [CGPoint]) {
        self.payload = payload
        self.symbology = symbology
        self.corners = corners
    }

    /// Тот же код на картинке, отражённой по горизонтали.
    public func mirrored() -> ScannedCode {
        ScannedCode(payload: payload, symbology: symbology, corners: corners.map { CGPoint(x: 1 - $0.x, y: $0.y) })
    }
}

/// Все двумерные и линейные коды на картинке или кадре камеры: сверху вниз, слева направо.
public func decodeCodes(_ handler: VNImageRequestHandler) -> [ScannedCode] {
    let request = VNDetectBarcodesRequest()
    try? handler.perform([request])
    let found = (request.results ?? []).compactMap { r in
        r.payloadStringValue.map {
            ScannedCode(payload: $0,
                        symbology: r.symbology.rawValue.replacingOccurrences(of: "VNBarcodeSymbology", with: ""),
                        corners: [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft])
        }
    }
    return found.filter(\.isPlausible).sorted { a, b in
        let (p, q) = (a.corners[0], b.corners[0])
        return abs(p.y - q.y) > 0.1 ? p.y > q.y : p.x < q.x
    }
}

public func decodeCodes(_ image: CGImage) -> [ScannedCode] {
    decodeCodes(VNImageRequestHandler(cgImage: image))
}
