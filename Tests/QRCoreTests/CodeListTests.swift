import Foundation
import Testing
@testable import QRCore

private let start = Date(timeIntervalSince1970: 0)

@Test func numbersStayWhileSameObject() {
    var list = CodeList()
    list.add(["a", "b"], at: start)
    list.selected = "b"
    list.add(["b"], at: start + 1)
    list.add(["c", "a"], at: start + 2)
    #expect(list.items == ["a", "b", "c"])
    #expect(list.selected == "b")
}

@Test func missedFrameKeepsList() {
    var list = CodeList()
    list.add(["a"], at: start)
    list.add(["b"], at: start + 0.5) // прежний в этом кадре не распознался
    #expect(list.items == ["a", "b"])
}

@Test func otherObjectReplacesList() {
    var list = CodeList()
    list.add(["a", "b"], at: start)
    list.add([], at: start + 5)
    #expect(list.items == ["a", "b"])
    list.add(["x", "x"], at: start + 6)
    #expect(list.items == ["x"])
    #expect(list.selected == "x")
}

@Test func mirroring() {
    let code = ScannedCode(payload: "a", symbology: "QR", corners: [CGPoint(x: 0.25, y: 0.5)])
    #expect(code.mirrored().corners == [CGPoint(x: 0.75, y: 0.5)])
}
