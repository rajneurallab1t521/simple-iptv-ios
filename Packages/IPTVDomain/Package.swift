// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "IPTVDomain",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "IPTVDomain",
            targets: ["IPTVDomain"]
        )
    ],
    targets: [
        .target(
            name: "IPTVDomain",
            path: "Sources/IPTVDomain"
        )
    ]
)
