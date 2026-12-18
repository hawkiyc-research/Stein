// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Stein",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Stein", targets: ["Stein"])],
    targets: [
        .target(name: "SteinAuthorization"),
        .executableTarget(name: "SteinAskPass", dependencies: ["SteinAuthorization"]),
        .target(name: "SteinCore", dependencies: ["SteinAuthorization"]),
        .target(name: "SteinPermissions"),
        .executableTarget(name: "Stein", dependencies: ["SteinCore","SteinAuthorization","SteinPermissions"]),
        .executableTarget(name: "SteinLogin"),
        .testTarget(name: "SteinCoreTests", dependencies: ["SteinCore","SteinAuthorization"]),
        .testTarget(name: "SteinAppTests", dependencies: ["Stein","SteinCore","SteinAuthorization"])
    ]
)
