// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "IPTVData",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "IPTVData",
            targets: ["IPTVData"]
        )
    ],
    dependencies: [
        .package(path: "../IPTVCore"),
        .package(path: "../IPTVDomain")
    ],
    targets: [
        .target(
            name: "IPTVData",
            dependencies: [
                .product(name: "IPTVCore", package: "IPTVCore"),
                .product(name: "IPTVDomain", package: "IPTVDomain")
            ],
            path: "Sources/IPTVData"
        )
    ]
)
