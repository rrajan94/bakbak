// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "bakbak",
    platforms: [.macOS("14.4")],
    targets: [
        .systemLibrary(name: "CTinyASR"),
        .target(
            name: "BakbakCore",
            dependencies: ["CTinyASR"],
            linkerSettings: [.unsafeFlags(["-L\(Context.packageDirectory)/vendor/tinyasr/target/release"])]
        ),
        .executableTarget(name: "Bakbak", dependencies: ["BakbakCore"]),
        .executableTarget(name: "bakbak-bench", dependencies: ["BakbakCore"]),
        .testTarget(name: "BakbakCoreTests", dependencies: ["BakbakCore"]),
    ]
)
