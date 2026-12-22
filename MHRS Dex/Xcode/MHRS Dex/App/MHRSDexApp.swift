//
//  MHRSDexApp.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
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

    func showAboutPanel() {
        AboutPanel.show()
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
        default:
            let title = Module(moduleID: moduleID)?.title ?? moduleID.rawValue
            return PlaceholderModuleController(title: title)
        }
    }
}
