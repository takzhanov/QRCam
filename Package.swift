// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "qrcam",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "QRCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "qrcam", dependencies: ["QRCore"], path: "Sources/App", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "QRCoreTests", dependencies: ["QRCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ])
