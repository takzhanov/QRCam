import CoreImage.CIFilterBuiltins
import Foundation
import Testing
@testable import QRCore

private func code(_ payload: String, _ symbology: String) -> ScannedCode {
    ScannedCode(payload: payload, symbology: symbology, corners: [CGPoint(x: 0, y: 0), CGPoint(x: 0.1, y: 0.1)])
}

@Test func barcodeNeedsRepeatedReads() {
    var confirmation = Confirmation()
    let start = Date(timeIntervalSince1970: 0)
    let frame = [code("DEMO12345678", "Code128"), code("x", "QR")]
    for i in 0..<4 {
        #expect(confirmation.filter(frame, at: start + Double(i) * 0.1).map(\.payload) == ["x"])
    }
    #expect(confirmation.filter(frame, at: start + 0.4).count == 2)
    #expect(confirmation.filter(frame, at: start + 9).count == 2)
}

@Test func scatteredMisreadsNeverPass() {
    var confirmation = Confirmation()
    for i in 0..<20 {
        let now = Date(timeIntervalSince1970: Double(i))
        #expect(confirmation.filter([code("5542155187977", "EAN13")], at: now).isEmpty)
    }
}

@Test func garbageAndDisagreement() {
    #expect(!code("(<l", "Code128").isPlausible)
    #expect(!code("ab\u{1}cd", "Code128").isPlausible)
    #expect(code("ab\u{1D}cd", "Code128").isPlausible)
    let a = code("1111", "EAN13"), b = code("2222", "EAN13"), q = code("q", "QR")
    #expect(agreed([[a, q], [a], [b]]).map(\.payload) == ["1111", "q"])
}

@Test func cleanBarcodeSurvivesThoroughSearch() throws {
    let filter = CIFilter.code128BarcodeGenerator()
    filter.message = Data("DEMO12345678".utf8)
    let output = try #require(filter.outputImage).transformed(by: .init(scaleX: 4, y: 4))
    let white = CIImage(color: .white).cropped(to: output.extent.insetBy(dx: -200, dy: -200))
    let image = try #require(CIContext().createCGImage(output.composited(over: white), from: white.extent))
    let found = decodeThoroughly(image)
    #expect(found.map(\.payload) == ["DEMO12345678"])
    #expect((found.first?.bounds.width ?? 0) > 0.2)
}
