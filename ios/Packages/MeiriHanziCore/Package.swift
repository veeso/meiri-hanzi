// swift-tools-version: 6.0
// SPDX-License-Identifier: MPL-2.0

import PackageDescription

let package = Package(
    name: "MeiriHanziCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MeiriHanziCore", targets: ["MeiriHanziCore"]),
    ],
    targets: [
        .target(name: "MeiriHanziCore"),
        .testTarget(name: "MeiriHanziCoreTests", dependencies: ["MeiriHanziCore"]),
    ],
    swiftLanguageModes: [.v5]
)
