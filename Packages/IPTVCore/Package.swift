// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "IPTVCore",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "IPTVCore",
            targets: ["IPTVCore"]
        )
    ],
    targets: [
        .target(
            name: "IPTVCore",
            path: "Sources/IPTVCore"
        )
    ]
)
