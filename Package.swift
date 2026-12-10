// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ClipSnap",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ClipSnapKit", targets: ["ClipSnapKit"]),
        .executable(name: "ClipSnap", targets: ["ClipSnap"]),
        .executable(name: "ClipSnapVerify", targets: ["ClipSnapVerify"])
    ],
    targets: [
        .target(
            name: "ClipSnapKit",
            path: "Sources/ClipSnap"
        ),
        .executableTarget(
            name: "ClipSnap",
            dependencies: ["ClipSnapKit"],
            path: "Sources/ClipSnapEntry"
        ),
        .executableTarget(
            name: "ClipSnapVerify",
            dependencies: ["ClipSnapKit"],
            path: "Tests/ClipSnapVerify"
        )
    ]
)
