//
//  MHXXDexApp.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/12/10.
//

import AppKit
import DexAppKit
import Observation

@main
enum MHXXDexApp {
    static func main() {
        DexAppDelegate.run(configuration: MHXXDexConfiguration())
    }
}

/// MHXX-specific settings beyond `DexSettings`.
@MainActor
@Observable
final class MHXXSettings {
    static let shared = MHXXSettings()

    /// The Handicraft level (0–2) weapon sharpness is shown at, in the list and the detail,
    /// as the exe's +0 / +1 / +2 radios pick it.
    var weaponHandicraftLevel: Int {
        didSet { defaults.set(weaponHandicraftLevel, forKey: Keys.weaponHandicraftLevel) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        weaponHandicraftLevel = min(max(defaults.integer(forKey: Keys.weaponHandicraftLevel), 0), 2)
    }

    private enum Keys {
        static let weaponHandicraftLevel = "WeaponHandicraftLevel"
    }
}

/// Declarative configuration connecting `MHXX Dex` to the shared `DexAppKit` shell.
final class MHXXDexConfiguration: NSObject, DexAppConfiguration {
    let databaseResourceName = "mhxx"
    let defaultModuleID = Module.monster.moduleID

    private lazy var talismansWindowController = TalismanWindowController()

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
                let item = DexMainMenu.item(String(localized: "MyTalisman", table: "Dex"), #selector(MHXXDexConfiguration.showTalismansWindow(_:)))
                item.target = self
                return [item]
            }
        )
    }

    func setupBeforeLaunch() {
        _ = ArmorSetDocumentController()
    }

    func showAboutPanel() {
        AboutPanel.show()
    }

    /// Window ▸ My Talisman.
    @objc func showTalismansWindow(_ sender: Any?) {
        talismansWindowController.showWindow(sender)
    }

    func makeModuleController(for moduleID: DexModuleID, context: DexWindowContext) -> any DexModuleController {
        guard let module = Module(moduleID: moduleID) else {
            return PlaceholderModuleController(title: moduleID.rawValue)
        }
        return switch module {
        case .item: ItemModuleController(context: context)
        case .monster: MonsterModuleController(context: context)
        case .weapon: WeaponModuleController(context: context)
        case .armor: ArmorModuleController(context: context)
        case .skill: SkillModuleController(context: context)
        case .decoration: DecorationModuleController(context: context)
        case .quest: QuestModuleController(context: context)
        case .location: LocationModuleController(context: context)
        case .arenaQuest: ArenaQuestModuleController(context: context)
        case .palicoWeapon: PalicoWeaponModuleController(context: context)
        case .palicoArmor: PalicoArmorModuleController(context: context)
        case .meownsterHunters: MeownsterModuleController(context: context)
        case .kinsect: KinsectModuleController(context: context)
        case .hornMelody: HornMelodyModuleController(context: context)
        case .bowgunAmmo: BowgunAmmoModuleController(context: context)
        case .combination: CombinationModuleController(context: context)
        case .veggieElder: VeggieElderModuleController(context: context)
        case .huntersForHire: HuntersForHireModuleController(context: context)
        case .award: AwardModuleController(context: context)
        case .armorSetBuilder: ArmorSetBuilderModuleController()
        case .armorSetFinder: ArmorSetFinderModuleController(context: context)
        }
    }
}

extension DexAppDelegate {
    var mhxxConfiguration: MHXXDexConfiguration? {
        configuration as? MHXXDexConfiguration
    }

    static var currentDatabase: Result<Database, DatabaseError> {
        shared?.database ?? .failure(.notFound("mhxx.sqlite"))
    }

    func showTalismansWindow(_ sender: Any?) {
        mhxxConfiguration?.showTalismansWindow(sender)
    }
}
