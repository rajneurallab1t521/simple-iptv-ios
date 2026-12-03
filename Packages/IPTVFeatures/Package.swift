// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "IPTVFeatures",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "IPTVFeatures",
            targets: ["IPTVFeatures"]
        )
    ],
    dependencies: [
        .package(path: "../IPTVCore"),
        .package(path: "../IPTVDomain"),
        .package(path: "../IPTVData"),
        .package(path: "../IPTVPlayback")
    ],
    targets: [
        .target(
            name: "IPTVFeatures",
            dependencies: [
                .product(name: "IPTVCore", package: "IPTVCore"),
                .product(name: "IPTVDomain", package: "IPTVDomain"),
                .product(name: "IPTVData", package: "IPTVData"),
                .product(name: "IPTVPlayback", package: "IPTVPlayback")
            ],
            path: "Sources/IPTVFeatures"
        )
    ]
)
