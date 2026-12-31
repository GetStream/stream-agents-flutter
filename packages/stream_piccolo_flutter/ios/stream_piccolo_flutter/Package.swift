// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "stream_piccolo_flutter",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "stream-piccolo-flutter", targets: ["stream_piccolo_flutter"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/GetStream/piccolo-rtc-swift.git", exact: "2.2.0"),
    ],
    targets: [
        .target(
            name: "stream_piccolo_flutter",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "PiccoloRTC", package: "piccolo-rtc-swift"),
            ]
        )
    ]
)
