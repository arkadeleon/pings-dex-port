// swift-tools-version: 6.2
//
//  Package.swift
//  DexKit
//
//  Created by Leon Li on 2026/12/10.
//

import PackageDescription

let sharedSwiftSettings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "DexKit",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .library(name: "DexAppKit", targets: ["DexAppKit"]),
        .library(name: "MHDexKit", targets: ["MHDexKit"]),
    ],
    targets: [
        .target(
            name: "DexAppKit",
            swiftSettings: sharedSwiftSettings,
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]
        ),
        .target(
            name: "MHDexKit",
            dependencies: ["DexAppKit"],
            swiftSettings: sharedSwiftSettings
        ),
    ],
    swiftLanguageModes: [.v5]
)
