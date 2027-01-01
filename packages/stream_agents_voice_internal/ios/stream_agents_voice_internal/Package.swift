// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "stream_agents_voice_internal",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "stream-agents-voice-internal", targets: ["stream_agents_voice_internal"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "stream_agents_voice_internal",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
