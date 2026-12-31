// Картинки выдуманных предметов с кодами для скриншотов: swift tools/demo-scenes.swift <папка>
import AppKit
import CoreImage.CIFilterBuiltins

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let ci = CIContext()

func image(_ output: CIImage, _ scale: CGFloat) -> CGImage {
    let big = output.transformed(by: .init(scaleX: scale, y: scale))
    return ci.createCGImage(big, from: big.extent)!
}
func qr(_ text: String) -> CGImage {
    let f = CIFilter.qrCodeGenerator(); f.message = Data(text.utf8); return image(f.outputImage!, 10)
}
func barcode(_ text: String) -> CGImage {
    let f = CIFilter.code128BarcodeGenerator(); f.message = Data(text.utf8); return image(f.outputImage!, 6)
}
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
func box(_ rect: CGRect, _ fill: NSColor, _ radius: CGFloat = 0) {
    fill.setFill(); NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}
func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ c: NSColor, bold: Bool = false) {
    (s as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [
        .font: bold ? NSFont.systemFont(ofSize: size, weight: .heavy) : NSFont.systemFont(ofSize: size), .foregroundColor: c])
}
/// Белая подложка с кодом, без сглаживания модулей.
func place(_ code: CGImage, _ rect: CGRect) {
    box(rect.insetBy(dx: -18, dy: -18), .white, 10)
    let c = NSGraphicsContext.current!.cgContext
    c.interpolationQuality = .none
    c.draw(code, in: rect)
}
func scene(_ name: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 960, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    box(CGRect(x: 0, y: 0, width: 1280, height: 960), color(0.83, 0.77, 0.69))
    draw()
    NSGraphicsContext.current?.flushGraphics()
    try! rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
}

scene("pack.png") {
    box(CGRect(x: 250, y: 50, width: 780, height: 860), color(0.11, 0.12, 0.14), 36)
    text("DEMO", 320, 740, 110, .white, bold: true)
    text("COFFEE", 320, 630, 110, .white, bold: true)
    text("Выдуманная пачка для примера", 324, 590, 28, color(0.7, 0.7, 0.72))
    place(barcode("DEMO12345678"), CGRect(x: 340, y: 380, width: 600, height: 130))
    place(qr("https://example.com/brew-guide"), CGRect(x: 340, y: 110, width: 190, height: 190))
    text("Как заваривать", 560, 190, 26, .white)
    place(qr("SN-2026-000123"), CGRect(x: 810, y: 110, width: 150, height: 150))
}

scene("wifi.png") {
    box(CGRect(x: 320, y: 110, width: 640, height: 740), .white, 40)
    text("Гостевой Wi-Fi", 430, 730, 56, color(0.11, 0.12, 0.14), bold: true)
    place(qr("WIFI:T:WPA;S:Demo Cafe;P:demo-password;;"), CGRect(x: 440, y: 260, width: 400, height: 400))
    text("Наведите камеру", 500, 160, 34, color(0.45, 0.45, 0.48))
}
