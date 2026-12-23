//
//  MHSetToolsConfiguration.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// Points-based Monster Hunter skill calculation rules for `SkillCalculator` and `ArmorSetFinder`.
public struct MHSkillRules: Hashable, Sendable {
    /// Skill tree ID for Torso Up (`1` in classic MH games), or `nil` if unsupported.
    public let torsoUpTreeID: Int?
    /// Skill tree ID for Secret Arts / Skill +2 (`204` in MHXX), or `nil` if unsupported.
    public let secretArtsTreeID: Int?
    /// Skill tree ID for Talisman Boost / Double Talisman (`205` in MHXX), or `nil` if unsupported.
    public let talismanBoostTreeID: Int?

    public init(
        torsoUpTreeID: Int? = 1,
        secretArtsTreeID: Int? = nil,
        talismanBoostTreeID: Int? = nil
    ) {
        self.torsoUpTreeID = torsoUpTreeID
        self.secretArtsTreeID = secretArtsTreeID
        self.talismanBoostTreeID = talismanBoostTreeID
    }
}

/// Host-app configuration for the shared classic Monster Hunter Set Tools
/// (Armor Set Builder, Armor Set Finder, My Talisman, and Blacklist).
@MainActor
public struct MHSetToolsConfiguration: Sendable {
    public static var current = MHSetToolsConfiguration(
        documentFileType: "com.github.arkadeleon.mhdex.armorset",
        documentExtension: "mhset",
        gameShortName: "MH",
        defaultStorageFolder: "com.github.arkadeleon.MHDex",
        builderTitle: String(localized: "Armor Set Builder", bundle: .module),
        builderIconName: "Module_Asb",
        skillRules: MHSkillRules(),
        excludeZeroPriceJewels: false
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
    public let skillRules: MHSkillRules
    /// When `true`, excludes `DB_Jew` rows with `Price <= 0` (such as MH4G excavated relic-only jewels)
    /// from the Armor Set Finder and Blacklist.
    public let excludeZeroPriceJewels: Bool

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
        skillRules: MHSkillRules,
        excludeZeroPriceJewels: Bool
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
        self.skillRules = skillRules
        self.excludeZeroPriceJewels = excludeZeroPriceJewels
    }

    public static func configure(_ configuration: MHSetToolsConfiguration) {
        current = configuration
    }
}
