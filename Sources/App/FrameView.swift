import AppKit
import QRCore
import SwiftUI

/// Рамка на картинке: где код, его номер и выбран ли он.
struct Mark {
    let code: ScannedCode
    let number: Int
    let selected: Bool
    var color: NSColor { selected ? .systemGreen : .systemYellow }
}

/// Картинка и рамки одним слоем - меняются одновременно.
struct FrameView: NSViewRepresentable {
    let image: CGImage?
    let marks: [Mark]
    let failedRegion: CGRect?
    let select: (String) -> Void
    /// Начали тянуть рамку: картинку пора остановить.
    let dragStarted: () -> Void
    let dragged: (CGRect) -> Void

    final class View: NSView {
        private let picture = CALayer()
        private let overlay = CALayer()
        private var outlines: [(path: CGPath, payload: String)] = []
        var image: CGImage?
        var marks: [Mark] = []
        var select: ((String) -> Void)?
        var failedRegion: CGRect?
        var dragStarted: (() -> Void)?
        var dragged: ((CGRect) -> Void)?
        private var start: CGPoint?
        private var selection: CGRect?

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            picture.contentsGravity = .resize
            layer?.addSublayer(picture)
            layer?.addSublayer(overlay)
        }
        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            draw()
        }

        func draw() {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            defer { CATransaction.commit() }
            overlay.sublayers = nil
            outlines = []
            picture.contents = image
            guard let image, bounds.width > 0 else { return }
            let scale = min(bounds.width / CGFloat(image.width), bounds.height / CGFloat(image.height))
            let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            picture.frame = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                                   width: size.width, height: size.height)
            overlay.frame = bounds
            for mark in marks {
                let corners = mark.code.corners.map {
                    CGPoint(x: picture.frame.minX + $0.x * size.width, y: picture.frame.minY + $0.y * size.height)
                }
                let center = CGPoint(x: corners.map(\.x).reduce(0, +) / CGFloat(corners.count),
                                     y: corners.map(\.y).reduce(0, +) / CGFloat(corners.count))
                // рамка чуть шире кода, чтобы не закрывать его
                let path = CGMutablePath()
                path.addLines(between: corners.map {
                    CGPoint(x: center.x + ($0.x - center.x) * 1.18, y: center.y + ($0.y - center.y) * 1.18)
                })
                path.closeSubpath()

                let shape = CAShapeLayer()
                shape.path = path
                shape.fillColor = nil
                shape.lineJoin = .round
                shape.strokeColor = mark.color.cgColor
                shape.lineWidth = mark.selected ? 4 : 2.5
                overlay.addSublayer(shape)

                let box = path.boundingBox
                let label = CATextLayer()
                label.string = "\(mark.number)"
                label.font = NSFont.boldSystemFont(ofSize: 13)
                label.fontSize = 13
                label.alignmentMode = .center
                label.foregroundColor = NSColor.black.cgColor
                label.backgroundColor = mark.color.cgColor
                label.cornerRadius = 4
                label.contentsScale = window?.backingScaleFactor ?? 2
                label.frame = CGRect(x: box.minX, y: box.maxY + 3, width: 22, height: 17)
                overlay.addSublayer(label)
                outlines.append((path, mark.code.payload))
            }
            let failed = failedRegion.map {
                CGRect(x: picture.frame.minX + $0.minX * size.width, y: picture.frame.minY + $0.minY * size.height,
                       width: $0.width * size.width, height: $0.height * size.height)
            }
            if let rect = selection ?? failed {
                let shape = CAShapeLayer()
                shape.path = CGPath(rect: rect, transform: nil)
                shape.fillColor = NSColor.white.withAlphaComponent(0.15).cgColor
                shape.strokeColor = (selection == nil ? NSColor.systemRed : .white).cgColor
                shape.lineWidth = 2
                shape.lineDashPattern = [6, 4]
                overlay.addSublayer(shape)
            }
        }

        override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

        override func mouseDown(with event: NSEvent) {
            start = convert(event.locationInWindow, from: nil)
            selection = nil
        }

        override func mouseDragged(with event: NSEvent) {
            guard let start else { return }
            let point = convert(event.locationInWindow, from: nil)
            let rect = CGRect(x: min(start.x, point.x), y: min(start.y, point.y),
                              width: abs(point.x - start.x), height: abs(point.y - start.y))
            guard selection != nil || max(rect.width, rect.height) > 6 else { return }
            if selection == nil { dragStarted?() }
            selection = rect
            draw()
        }

        override func mouseUp(with event: NSEvent) {
            defer { start = nil; selection = nil; draw() }
            let frame = picture.frame
            if let rect = selection, frame.width > 0 {
                dragged?(CGRect(x: (rect.minX - frame.minX) / frame.width, y: (rect.minY - frame.minY) / frame.height,
                                width: rect.width / frame.width, height: rect.height / frame.height))
            } else if let point = start, let hit = outlines.first(where: { $0.path.contains(point) }) {
                select?(hit.payload)
            }
        }
    }

    func makeNSView(context _: Context) -> View { View(frame: .zero) }
    func updateNSView(_ view: View, context _: Context) {
        view.image = image
        view.marks = marks
        view.select = select
        view.failedRegion = failedRegion
        view.dragStarted = dragStarted
        view.dragged = dragged
        view.draw()
    }
}
