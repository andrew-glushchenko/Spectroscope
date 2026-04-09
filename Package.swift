// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Spectroscope",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "Spectroscope",
            path: "Sources/Spectroscope",
            linkerSettings: [
                .linkedFramework("Accelerate")
            ]
        )
    ]
)
