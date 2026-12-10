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

    func makeModuleController(for moduleID: DexModuleID, navigator: DexNavigator) -> any DexModuleController {
        guard let module = Module(moduleID: moduleID) else {
            return PlaceholderModuleController(title: moduleID.rawValue)
        }
        return switch module {
        case .item: ItemModuleController(navigator: navigator)
        case .monster: MonsterModuleController(navigator: navigator)
        case .weapon: WeaponModuleController(navigator: navigator)
        case .armor: ArmorModuleController(navigator: navigator)
        case .skill: SkillModuleController(navigator: navigator)
        case .decoration: DecorationModuleController(navigator: navigator)
        case .quest: QuestModuleController(navigator: navigator)
        case .location: LocationModuleController(navigator: navigator)
        case .arenaQuest: ArenaQuestModuleController(navigator: navigator)
        case .palicoWeapon: PalicoWeaponModuleController(navigator: navigator)
        case .palicoArmor: PalicoArmorModuleController(navigator: navigator)
        case .meownsterHunters: MeownsterModuleController(navigator: navigator)
        case .kinsect: KinsectModuleController(navigator: navigator)
        case .hornMelody: HornMelodyModuleController(navigator: navigator)
        case .bowgunAmmo: BowgunAmmoModuleController(navigator: navigator)
        case .combination: CombinationModuleController(navigator: navigator)
        case .veggieElder: VeggieElderModuleController(navigator: navigator)
        case .huntersForHire: HuntersForHireModuleController(navigator: navigator)
        case .award: AwardModuleController(navigator: navigator)
        case .armorSetBuilder: ArmorSetBuilderModuleController()
        case .armorSetFinder: ArmorSetFinderModuleController()
        }
    }
}

extension DexAppDelegate {
    var mhxxConfiguration: MHXXDexConfiguration? {
        configuration as? MHXXDexConfiguration
    }

    func showTalismansWindow(_ sender: Any?) {
        mhxxConfiguration?.showTalismansWindow(sender)
    }
}
