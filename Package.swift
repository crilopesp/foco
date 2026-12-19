// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Foco",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Foco", targets: ["Foco"])
    ],
    targets: [
        .executableTarget(
            name: "Foco",
            path: "Sources/Foco",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics")
            ]
        )
    ]
)
