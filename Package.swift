// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "CAS-StorekitHelper",
    platforms: [
        .iOS("26.0"),
        .macCatalyst("26.0")
    ],
    products: [
        .library(
            name: "CASStorekitHelper",
            targets: ["CASStorekitHelper"]
        )
    ],
    targets: [
        .target(
            name: "CASStorekitHelper"
        ),
        .testTarget(
            name: "CASStorekitHelperTests",
            dependencies: ["CASStorekitHelper"]
        )
    ]
)
