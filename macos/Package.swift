// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DesktopCockpit",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "DesktopCockpit",
            path: "Sources/DesktopCockpit",
            exclude: ["Info.plist"],
            resources: [
                .process("Resources")
            ]
        )
    ]
)
