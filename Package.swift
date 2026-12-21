// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Stein",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Stein", targets: ["Stein"]),
               .executable(name: "SteinUpdater", targets: ["SteinUpdater"])],
    targets: [
        .target(name: "SteinLocalization"),
        .target(name: "SteinAuthorization"),
        .executableTarget(name: "SteinAskPass", dependencies: ["SteinLocalization","SteinAuthorization"]),
        .target(name: "SteinCore", dependencies: ["SteinLocalization","SteinAuthorization"]),
        .target(name: "SteinPermissions"),
        .target(name: "SteinBridge", dependencies: ["SteinLocalization","SteinCore","SteinAuthorization","SteinPermissions"]),
        .executableTarget(name: "SteinUpdater", dependencies: ["SteinLocalization","SteinCore","SteinBridge","SteinPermissions"]),
        .executableTarget(name: "Stein", dependencies: ["SteinLocalization","SteinCore","SteinAuthorization","SteinPermissions","SteinBridge"]),
        .executableTarget(name: "SteinLogin"),
        .testTarget(name: "SteinCoreTests", dependencies: ["SteinLocalization","SteinCore","SteinAuthorization"]),
        .testTarget(name: "SteinAppTests", dependencies: ["SteinLocalization","Stein","SteinCore","SteinAuthorization","SteinBridge"])
    ]
)
