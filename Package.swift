// swift-tools-version: 6.2
/*-------------------------------------------------------------------------------------------------------------------------
     File: Package.swift
   Author: Kevin Messina
  Created: 8/23/26
 Modified: 08/23/2026 03:50 PM EDT
  Version: 1
   Source: CODEX: (GPT-5) 🤖AI Code a portion or all of this code.
 
©2026 Creative App Solutions, LLC. - All Rights Reserved.
--------------------------------------------------------------------------------------------------------------------------
NOTES:
-------------------------------------------------------------------------------------------------------------------------*/

import PackageDescription

let package = Package(
    name: "CAS-StorekitHelper",
    platforms: [
        .iOS(.v26),
        .macCatalyst(.v26),
        .macOS(.v26)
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
