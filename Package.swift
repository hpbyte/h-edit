// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "h-edit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "h-edit", targets: ["HEdit"])
    ],
    targets: [
        .executableTarget(
            name: "HEdit",
            path: "Sources/HEdit",
            resources: [
                .copy("Resources/web")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
