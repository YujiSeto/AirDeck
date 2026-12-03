// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AirDeckProtocol",
    platforms: [
        .macOS(.v13),
        .iOS(.v16)
    ],
    products: [
        .library(
            name: "AirDeckProtocol",
            targets: ["AirDeckProtocol"]
        )
    ],
    targets: [
        .target(
            name: "AirDeckProtocol",
            path: "Sources/AirDeckProtocol"
        ),
        .testTarget(
            name: "AirDeckProtocolTests",
            dependencies: ["AirDeckProtocol"],
            path: "Tests/AirDeckProtocolTests"
        )
    ]
)
