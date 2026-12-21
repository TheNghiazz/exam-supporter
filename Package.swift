// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "HeadphoneCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "HeadphoneCore", targets: ["HeadphoneCore"])],
    targets: [
        .target(name: "HeadphoneCore"),
        .testTarget(name: "HeadphoneCoreTests", dependencies: ["HeadphoneCore"])
    ]
)
