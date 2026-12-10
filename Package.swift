// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Rim",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CShim",
            linkerSettings: [.linkedFramework("CoreGraphics"), .linkedFramework("CoreFoundation")]
        ),
        .target(name: "RimCore"),
        .executableTarget(
            name: "Rim",
            dependencies: ["CShim", "RimCore"],
            linkerSettings: [.linkedFramework("ServiceManagement")]
        ),
        .testTarget(name: "RimCoreTests", dependencies: ["RimCore"]),
    ]
)
