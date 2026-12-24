// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Passmin",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "PassminApp", resources: [.process("Resources"), .copy("../../PRIVACY.md")]),
        .testTarget(name: "PassminTests", dependencies: ["PassminApp"])
    ],
    swiftLanguageModes: [.v5]
)
