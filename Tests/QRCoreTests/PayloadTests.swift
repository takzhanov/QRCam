import CoreImage.CIFilterBuiltins
import Foundation
import Testing
@testable import QRCore

@Test func wifi() {
    #expect(Payload.parse("WIFI:T:WPA;S:home;P:secret;;")
        == .wifi(WiFi(ssid: "home", password: "secret", security: "WPA", hidden: false)))
}

@Test func wifiEscapesAndOrder() {
    #expect(Payload.parse(#"wifi:S:a\;b\:c;H:true;P:p\\q\"r;T:SAE;;"#)
        == .wifi(WiFi(ssid: "a;b:c", password: #"p\q"r"#, security: "SAE", hidden: true)))
}

@Test func wifiWithoutNameIsText() {
    #expect(Payload.parse("WIFI:T:WPA;P:x;;") == .text)
}

@Test func kinds() {
    #expect(Payload.parse("https://example.com/a?b=1") == .web(URL(string: "https://example.com/a?b=1")!))
    #expect(Payload.parse("otpauth://totp/x?secret=A").isSecret)
    #expect(Payload.parse("FIDO:/12345") == .passkey)
    #expect(Payload.parse("MT:Y.K9042C00KA0648G00") == .matter)
    #expect(Payload.parse("BEGIN:VCARD\nFN:A\nEND:VCARD") == .contact)
    #expect(Payload.parse("tel:+100") == .link(URL(string: "tel:+100")!))
    #expect(Payload.parse("просто текст: с двоеточием") == .text)
    #expect(Payload.parse("https:") == .text)
    #expect(Payload.parse("010460000000000021abc\u{1D}93xyz") == .marking)
}

@Test func decodesGeneratedImage() throws {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data("WIFI:T:WPA;S:кафе;P:12345678;;".utf8)
    let output = try #require(filter.outputImage).transformed(by: .init(scaleX: 10, y: 10))
    let image = try #require(CIContext().createCGImage(output, from: output.extent))
    let found = decodeCodes(image)
    #expect(found.map(\.payload) == ["WIFI:T:WPA;S:кафе;P:12345678;;"])
    #expect(found.first?.corners.count == 4)
    #expect(found.first?.symbology == "QR")
}
