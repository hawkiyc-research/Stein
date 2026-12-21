// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Stein",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Stein", targets: ["Stein"]),
               .executable(name: "SteinUpdater", targets: ["SteinUpdater"])],
    targets: [
        .target(name: "SteinAuthorization"),
        .executableTarget(name: "SteinAskPass", dependencies: ["SteinAuthorization"]),
        .target(name: "SteinCore", dependencies: ["SteinAuthorization"]),
        .target(name: "SteinPermissions"),
        .target(name: "SteinBridge", dependencies: ["SteinCore","SteinAuthorization","SteinPermissions"]),
        .executableTarget(name: "SteinUpdater", dependencies: ["SteinCore","SteinBridge","SteinPermissions"]),
        .executableTarget(name: "Stein", dependencies: ["SteinCore","SteinAuthorization","SteinPermissions","SteinBridge"]),
        .executableTarget(name: "SteinLogin"),
        .testTarget(name: "SteinCoreTests", dependencies: ["SteinCore","SteinAuthorization"]),
        .testTarget(name: "SteinAppTests", dependencies: ["Stein","SteinCore","SteinAuthorization","SteinBridge"])
    ]
)
