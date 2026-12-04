// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "IPTVPlayback",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "IPTVPlayback",
            targets: ["IPTVPlayback"]
        )
    ],
    dependencies: [
        .package(path: "../IPTVCore"),
        .package(path: "../IPTVDomain"),
        .package(url: "https://github.com/showbie/MobileVLCKit-SPM.git", exact: "3.7.3")
    ],
    targets: [
        .target(
            name: "IPTVPlayback",
            dependencies: [
                .product(name: "IPTVCore", package: "IPTVCore"),
                .product(name: "IPTVDomain", package: "IPTVDomain"),
                .product(name: "MobileVLCKit", package: "MobileVLCKit-SPM")
            ],
            path: "Sources/IPTVPlayback"
        )
    ]
)
