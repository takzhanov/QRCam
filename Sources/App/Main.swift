import AppKit
import QRCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    let camera = Camera()
    let model = Model()
    var window: NSWindow!

    func applicationDidFinishLaunching(_: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 620),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "QRCam"
        window.contentViewController = NSHostingController(rootView: ContentView(camera: camera, model: model))
        window.setContentSize(NSSize(width: 980, height: 620))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        camera.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool { true }
    func applicationWillTerminate(_: Notification) { camera.stop() }
}

@main
enum Main {
    static func main() {
        let args = CommandLine.arguments
        let app = NSApplication.shared
        // preview <файл.png> <значение или картинка с кодами> - снимок окна без камеры
        if args.count == 4, args[1] == "preview" {
            app.setActivationPolicy(.prohibited)
            let model = Model()
            if let image = NSImage(contentsOfFile: args[3])?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                model.show(image)
            } else {
                model.list.add([args[3]])
            }
            snapshot(ContentView(camera: Camera(), model: model), to: args[2])
            return
        }
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.mainMenu = menu()
        app.run()
    }

    static func menu() -> NSMenu {
        let main = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Завершить QRCam", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Правка")
        edit.addItem(withTitle: "Скопировать", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        for sub in [appMenu, edit] {
            let item = NSMenuItem()
            item.submenu = sub
            main.addItem(item)
        }
        return main
    }

    static func snapshot(_ view: some View, to path: String) {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 620),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "QRCam"
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        window.setContentSize(NSSize(width: 980, height: 620))
        window.backgroundColor = .windowBackgroundColor
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        // вместе с заголовком окна
        let frame = host.superview ?? host
        guard let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return }
        frame.cacheDisplay(in: frame.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
