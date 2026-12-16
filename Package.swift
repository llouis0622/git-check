// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GitCheck",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "GitCheckCore"),
        .executableTarget(name: "GitCheck", dependencies: ["GitCheckCore"]),
        .testTarget(name: "GitCheckCoreTests", dependencies: ["GitCheckCore"]),
    ]
)
