// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "bakbak",
    platforms: [.macOS("14.4")],
    targets: [
        .systemLibrary(name: "CTinyASR"),
        .executableTarget(
            name: "bakbak-bench",
            dependencies: ["CTinyASR"],
            linkerSettings: [.unsafeFlags(["-L\(Context.packageDirectory)/vendor/tinyasr/target/release"])]
        ),
    ]
)
