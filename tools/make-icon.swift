// Рисует значок приложения: swift tools/make-icon.swift resources/icon.icns docs/img/icon.png
import AppKit

func draw(_ side: Int) -> Data {
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.addPath(tile); c.clip()
    let colors = [CGColor(red: 0.16, green: 0.19, blue: 0.27, alpha: 1), CGColor(red: 0.06, green: 0.07, blue: 0.11, alpha: 1)]
    c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: nil)!,
                         start: CGPoint(x: 0, y: 924), end: CGPoint(x: 0, y: 100), options: [])
    // три метки QR и несколько модулей
    c.setFillColor(CGColor(gray: 1, alpha: 1))
    let unit: CGFloat = 40, x0: CGFloat = 292, y0: CGFloat = 292
    func cell(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1) {
        c.fill(CGRect(x: x0 + CGFloat(x) * unit, y: y0 + CGFloat(y) * unit, width: CGFloat(w) * unit, height: CGFloat(h) * unit))
    }
    for (x, y) in [(0, 6), (6, 6), (0, 0)] {
        cell(x, y, 5, 1); cell(x, y + 4, 5, 1); cell(x, y + 1, 1, 3); cell(x + 4, y + 1, 1, 3); cell(x + 2, y + 2)
    }
    for (x, y) in [(6, 0), (7, 1), (8, 0), (10, 0), (9, 2), (7, 3), (10, 3), (6, 2), (6, 4), (8, 4), (9, 4), (0, 5), (2, 5),
                   (3, 5), (5, 5), (5, 7), (5, 9), (5, 10), (5, 2), (7, 5), (10, 5)] {
        cell(x, y)
    }
    // уголки видоискателя
    c.setStrokeColor(CGColor(red: 0.2, green: 0.83, blue: 0.4, alpha: 1))
    c.setLineWidth(36); c.setLineCap(.round); c.setLineJoin(.round)
    for (x, y, dx, dy) in [(220, 220, 1, 1), (804, 220, -1, 1), (220, 804, 1, -1), (804, 804, -1, -1)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
        c.move(to: CGPoint(x: x, y: y + 130 * dy)); c.addLine(to: CGPoint(x: x, y: y)); c.addLine(to: CGPoint(x: x + 130 * dx, y: y))
    }
    c.strokePath()
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

let args = CommandLine.arguments
let set = FileManager.default.temporaryDirectory.appendingPathComponent("qrcam.iconset")
try? FileManager.default.removeItem(at: set)
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try! draw(size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try! draw(size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = try! Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", args[1]])
iconutil.waitUntilExit()
try! draw(256).write(to: URL(fileURLWithPath: args[2]))
