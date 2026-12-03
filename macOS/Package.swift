// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AirDeckMac",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "AirDeckServerCore",
            targets: ["AirDeckServerCore"]
        ),
        .executable(
            name: "AirDeckMac",
            targets: ["AirDeckMac"]
        )
    ],
    dependencies: [
        .package(path: "../Packages/AirDeckProtocol")
    ],
    targets: [
        .target(
            name: "AirDeckServerCore",
            dependencies: [
                .product(name: "AirDeckProtocol", package: "AirDeckProtocol")
            ],
            path: "Sources/AirDeckServerCore"
        ),
        .executableTarget(
            name: "AirDeckMac",
            dependencies: [
                "AirDeckServerCore",
                .product(name: "AirDeckProtocol", package: "AirDeckProtocol")
            ],
            path: "Sources/AirDeckMac"
        ),
        .testTarget(
            name: "AirDeckServerCoreTests",
            dependencies: [
                "AirDeckServerCore",
                .product(name: "AirDeckProtocol", package: "AirDeckProtocol")
            ],
            path: "Tests/AirDeckServerCoreTests"
        )
    ]
)
