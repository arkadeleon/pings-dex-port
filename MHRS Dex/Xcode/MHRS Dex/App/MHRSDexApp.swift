//
//  MHRSDexApp.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import MHDexKit
import Observation

@main
enum MHRSDexApp {
    @MainActor
    static func main() {
        DexAppDelegate.run(configuration: MHRSDexConfiguration())
    }
}

/// MHRS-specific settings beyond `DexSettings`.
@MainActor
@Observable
final class MHRSSettings {
    static let shared = MHRSSettings()

    /// Handicraft level (0–5) weapon sharpness is shown at in lists and details.
    var weaponHandicraftLevel: Int {
        didSet { defaults.set(weaponHandicraftLevel, forKey: Keys.weaponHandicraftLevel) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        weaponHandicraftLevel = min(max(defaults.integer(forKey: Keys.weaponHandicraftLevel), 0), 5)
    }

    private enum Keys {
        static let weaponHandicraftLevel = "WeaponHandicraftLevel"
    }
}

/// Declarative configuration connecting `MHRS Dex` to the shared `DexAppKit` shell.
@MainActor
final class MHRSDexConfiguration: NSObject, DexAppConfiguration {
    let databaseResourceName = "mhrs"
    let defaultModuleID = Module.monster.moduleID

    var sidebarSections: [DexSidebarSection] {
        Module.Section.allCases.map { section in
            DexSidebarSection(
                title: section.title,
                modules: section.modules.map(\.descriptor)
            )
        }
    }

    var menuExtensions: DexMenuExtensions {
        DexMenuExtensions(
            fileMenuItems: {
                let openRecent = NSMenu(title: String(localized: "Open Recent"))
                openRecent.addItem(DexMainMenu.item(String(localized: "Clear Menu"), #selector(NSDocumentController.clearRecentDocuments(_:))))
                let openRecentItem = NSMenuItem(title: openRecent.title, action: nil, keyEquivalent: "")
                openRecentItem.submenu = openRecent

                return [
                    DexMainMenu.item(String(localized: "New Armor Set"), #selector(NSDocumentController.newDocument(_:)), "n", [.command, .shift]),
                    .separator(),
                    DexMainMenu.item(String(localized: "Open…"), #selector(NSDocumentController.openDocument(_:)), "o"),
                    openRecentItem,
                    .separator(),
                    DexMainMenu.item(String(localized: "Close"), #selector(NSWindow.performClose(_:)), "w"),
                    DexMainMenu.item(String(localized: "Save…"), #selector(NSDocument.save(_:)), "s"),
                    DexMainMenu.item(String(localized: "Duplicate"), #selector(NSDocument.duplicate(_:)), "s", [.command, .shift]),
                    DexMainMenu.item(String(localized: "Revert to Saved"), #selector(NSDocument.revertToSaved(_:))),
                ]
            },
            windowMenuItems: { [weak self] in
                let item = DexMainMenu.item(String(localized: "MyTalisman", table: "Dex"), #selector(MHRSDexConfiguration.showTalismansWindow(_:)))
                item.target = self
                return [item]
            }
        )
    }

    var aboutInfo: DexAboutInfo? {
        DexAboutInfo(
            headline: String(localized: "A Mac port of Ping’s Dex for MHRS"),
            copyrightHeading: String(localized: "Copyright", table: "Dex"),
            copyrightText: "Copyright © 2021-2023 CAPCOM CO., LTD.\nAll Rights Reserved."
        )
    }

    func setupBeforeLaunch() {
        RiseSetToolsConfiguration.configure(RiseSetToolsConfiguration(
            documentFileType: "com.github.arkadeleon.mhrs-dex.armorset",
            documentExtension: "mhrsset",
            gameShortName: "MHRS",
            defaultStorageFolder: "com.github.arkadeleon.MHRS-Dex",
            builderTitle: Module.armorSetBuilder.title,
            builderIconName: Module.armorSetBuilder.iconName,
            maxSlotLevel: 4,
            maxTalismanRarity: 10,
            supportsMasterRank: true,
            supportsRampageDecorations: true
        ))
        _ = RiseArmorSetDocumentController()
    }

    /// Window ▸ My Talisman.
    @objc func showTalismansWindow(_ sender: Any?) {
        RiseTalismanWindowController.shared.showWindow(sender)
    }

    func makeModuleController(for moduleID: DexModuleID, context: DexWindowContext) -> any DexModuleController {
        switch Module(moduleID: moduleID) {
        case .monster:
            return MonsterModuleController(context: context)
        case .weapon:
            return WeaponModuleController(context: context)
        case .armor:
            return ArmorModuleController(context: context)
        case .skill:
            return SkillModuleController(context: context)
        case .decoration:
            return DecorationModuleController(context: context)
        case .rampageSkill:
            return RampageSkillModuleController(context: context)
        case .rampageDecoration:
            return RampageDecorationModuleController(context: context)
        case .item:
            return ItemModuleController(context: context)
        case .quest:
            return QuestModuleController(context: context)
        case .location:
            return LocationModuleController(context: context)
        case .hornMelody:
            return HornMelodyModuleController(context: context)
        case .palicoWeapon:
            return PalicoWeaponModuleController(context: context)
        case .palicoArmor:
            return PalicoArmorModuleController(context: context)
        case .meowcenaries:
            return MeowcenariesModuleController(context: context)
        case .combination:
            return CombinationModuleController(context: context)
        case .award:
            return AwardModuleController(context: context)
        case .armorSetBuilder:
            return RiseArmorSetBuilderModuleController()
        case .armorSetFinder:
            return RiseArmorSetFinderModuleController(context: context)
        case nil:
            return PlaceholderModuleController(title: moduleID.rawValue)
        }
    }
}

extension DexAppDelegate {
    var mhrsConfiguration: MHRSDexConfiguration? {
        configuration as? MHRSDexConfiguration
    }

    func showTalismansWindow(_ sender: Any?) {
        mhrsConfiguration?.showTalismansWindow(sender)
    }
}
