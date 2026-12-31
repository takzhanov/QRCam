import CoreImage.CIFilterBuiltins
import Foundation
import Testing
@testable import QRCore

private func canvas(_ codes: [(String, CGRect)]) throws -> CGImage {
    let context = try #require(CGContext(data: nil, width: 1200, height: 800, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 1200, height: 800))
    context.interpolationQuality = .none
    for (text, rect) in codes {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        let output = try #require(filter.outputImage)
        context.draw(try #require(CIContext().createCGImage(output, from: output.extent)), in: rect)
    }
    return try #require(context.makeImage())
}

@Test func twoCopiesStayTwo() throws {
    let image = try canvas([("same", CGRect(x: 100, y: 300, width: 200, height: 200)),
                            ("same", CGRect(x: 800, y: 300, width: 200, height: 200))])
    #expect(decodeThoroughly(image).count == 2)
}

@Test func regionReadsOnlyItsCode() throws {
    let image = try canvas([("left", CGRect(x: 100, y: 100, width: 200, height: 200)),
                            ("top-right", CGRect(x: 900, y: 600, width: 62, height: 62))])
    let found = decodeRegion(image, CGRect(x: 0.7, y: 0.7, width: 0.2, height: 0.2))
    #expect(found.map(\.payload) == ["top-right"])
    let bounds = try #require(found.first).bounds
    #expect(abs(bounds.midX - 931.0 / 1200) < 0.02)
    #expect(abs(bounds.midY - 631.0 / 800) < 0.02)
    #expect(decodeRegion(image, CGRect(x: 0.4, y: 0.4, width: 0.2, height: 0.2)).isEmpty)
}

@Test func insertNeverReplaces() {
    var list = CodeList()
    list.add(["a"], at: Date(timeIntervalSince1970: 0))
    list.insert(["b", "a"])
    #expect(list.items == ["a", "b"])
}
