// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Ghbdtn",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "GhbdtnCore", targets: ["GhbdtnCore"]),
        .executable(name: "Ghbdtn", targets: ["Ghbdtn"])
    ],
    targets: [
        .target(
            name: "GhbdtnCore",
            path: "Sources/GhbdtnCore"
        ),
        .executableTarget(
            name: "Ghbdtn",
            dependencies: ["GhbdtnCore"],
            path: "Sources/Ghbdtn",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices")
            ]
        ),
        .executableTarget(
            name: "GhbdtnSelfTest",
            dependencies: ["GhbdtnCore"],
            path: "Sources/GhbdtnSelfTest"
        ),
        .testTarget(
            name: "GhbdtnTests",
            dependencies: ["GhbdtnCore"],
            path: "Tests/GhbdtnTests"
        )
    ]
)
