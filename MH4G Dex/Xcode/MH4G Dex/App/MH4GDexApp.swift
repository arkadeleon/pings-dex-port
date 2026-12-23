//
//  MH4GDexApp.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import MHDexKit
import Observation

@main
enum MH4GDexApp {
    @MainActor
    static func main() {
        DexAppDelegate.run(configuration: MH4GDexConfiguration())
    }
}

/// MH4G-specific settings beyond `DexSettings`.
@MainActor
@Observable
final class MH4GSettings {
    static let shared = MH4GSettings()

    /// Whether weapon sharpness is shown with Sharpness +1 enabled (0 or 1).
    var weaponHandicraftLevel: Int {
        didSet { defaults.set(weaponHandicraftLevel, forKey: Keys.weaponHandicraftLevel) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        weaponHandicraftLevel = min(max(defaults.integer(forKey: Keys.weaponHandicraftLevel), 0), 1)
    }

    private enum Keys {
        static let weaponHandicraftLevel = "WeaponHandicraftLevel"
    }
}

/// Declarative configuration connecting `MH4G Dex` to the shared `DexAppKit` shell.
@MainActor
final class MH4GDexConfiguration: NSObject, DexAppConfiguration {
    let databaseResourceName = "mh4g"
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
                let item = DexMainMenu.item(String(localized: "MyTalisman", table: "Dex"), #selector(MH4GDexConfiguration.showTalismansWindow(_:)))
                item.target = self
                return [item]
            }
        )
    }

    var aboutInfo: DexAboutInfo? {
        DexAboutInfo(
            headline: String(localized: "A Mac port of Ping’s Dex for MH4G"),
            copyrightHeading: String(localized: "Copyright", table: "Dex"),
            copyrightText: "Copyright © 2013-2015 CAPCOM CO., LTD.\nAll Rights Reserved."
        )
    }

    func setupBeforeLaunch() {
        MHSetToolsConfiguration.configure(MHSetToolsConfiguration(
            documentFileType: "com.github.arkadeleon.mh4g-dex.armorset",
            documentExtension: "mh4gset",
            gameShortName: "MH4G",
            defaultStorageFolder: "com.github.arkadeleon.MH4G-Dex",
            builderTitle: Module.armorSetBuilder.title,
            builderIconName: Module.armorSetBuilder.iconName,
            skillRules: MHSkillRules(torsoUpTreeID: 1),
            excludeZeroPriceJewels: true
        ))
        _ = ArmorSetDocumentController()
    }

    /// Window ▸ My Talisman.
    @objc func showTalismansWindow(_ sender: Any?) {
        TalismanWindowController.shared.showWindow(sender)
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
        case .item:
            return ItemModuleController(context: context)
        case .quest:
            return QuestModuleController(context: context)
        case .location:
            return LocationModuleController(context: context)
        case .guildQuest:
            return GuildQuestModuleController(context: context)
        case .arenaQuest:
            return ArenaQuestModuleController(context: context)
        case .hornMelody:
            return HornMelodyModuleController(context: context)
        case .palicoWeapon:
            return PalicoWeaponModuleController(context: context)
        case .palicoArmor:
            return PalicoArmorModuleController(context: context)
        case .meownsterHunters:
            return MeownsterModuleController(context: context)
        case .huntersForHire:
            return HuntersForHireModuleController(context: context)
        case .wyporium:
            return WyporiumModuleController(context: context)
        case .veggieElder:
            return VeggieElderModuleController(context: context)
        case .combination:
            return CombinationModuleController(context: context)
        case .award:
            return AwardModuleController(context: context)
        case .armorSetBuilder:
            return ArmorSetBuilderModuleController()
        case .armorSetFinder:
            return ArmorSetFinderModuleController(context: context)
        default:
            let title = Module(moduleID: moduleID)?.title ?? moduleID.rawValue
            return PlaceholderModuleController(title: title)
        }
    }
}
