// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Detour",
    platforms: [.macOS("14.4")],
    targets: [
        .executableTarget(
            name: "Detour",
            path: "Sources/Detour",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
