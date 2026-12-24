//
//  RiseSetToolsConfiguration.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// Host-app configuration for the shared Rise / Sunbreak Monster Hunter Set Tools
/// (Armor Set Builder, Armor Set Finder, My Talisman, and Blacklist).
@MainActor
public struct RiseSetToolsConfiguration: Sendable {
    public static var current = RiseSetToolsConfiguration(
        documentFileType: "com.github.arkadeleon.mhrs-dex.armorset",
        documentExtension: "mhrsset",
        gameShortName: "MHRS",
        defaultStorageFolder: "com.github.arkadeleon.MHRS-Dex",
        builderTitle: String(localized: "Armor Set Builder", bundle: .module),
        builderIconName: "Module_Asb",
        maxSlotLevel: 4,
        maxTalismanRarity: 10,
        supportsMasterRank: true,
        supportsRampageDecorations: true
    )

    public let documentFileType: String
    public let documentExtension: String
    public let gameShortName: String
    public let defaultStorageFolder: String
    public let builderTitle: String
    public let builderIconName: String
    public let skillModuleID: DexModuleID
    public let armorModuleID: DexModuleID
    public let itemModuleID: DexModuleID
    /// Maximum decoration slot level (`3` in MHR, `4` in MHRS).
    public let maxSlotLevel: Int
    /// Maximum talisman rarity (`7` in MHR, `10` in MHRS).
    public let maxTalismanRarity: Int
    /// Whether Master Rank (`DB_Amr.Rank = 3`) exists (`false` in MHR, `true` in MHRS).
    public let supportsMasterRank: Bool
    /// Whether weapon Rampage decorations (`DB_RampDco`) exist (`false` in MHR, `true` in MHRS).
    public let supportsRampageDecorations: Bool

    public init(
        documentFileType: String,
        documentExtension: String,
        gameShortName: String,
        defaultStorageFolder: String,
        builderTitle: String,
        builderIconName: String,
        skillModuleID: DexModuleID = DexModuleID("Skl"),
        armorModuleID: DexModuleID = DexModuleID("Amr"),
        itemModuleID: DexModuleID = DexModuleID("Itm"),
        maxSlotLevel: Int,
        maxTalismanRarity: Int,
        supportsMasterRank: Bool,
        supportsRampageDecorations: Bool
    ) {
        self.documentFileType = documentFileType
        self.documentExtension = documentExtension
        self.gameShortName = gameShortName
        self.defaultStorageFolder = defaultStorageFolder
        self.builderTitle = builderTitle
        self.builderIconName = builderIconName
        self.skillModuleID = skillModuleID
        self.armorModuleID = armorModuleID
        self.itemModuleID = itemModuleID
        self.maxSlotLevel = maxSlotLevel
        self.maxTalismanRarity = maxTalismanRarity
        self.supportsMasterRank = supportsMasterRank
        self.supportsRampageDecorations = supportsRampageDecorations
    }

    public static func configure(_ configuration: RiseSetToolsConfiguration) {
        current = configuration
    }
}
