// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AppShelf",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "AppShelf", resources: [.copy("Assets/Seagull.png")]),
        .testTarget(name: "AppShelfTests", dependencies: ["AppShelf"])
    ]
)
