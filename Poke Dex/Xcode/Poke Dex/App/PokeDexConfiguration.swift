//
//  PokeDexConfiguration.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Declarative configuration connecting `Poke Dex` to the shared `DexAppKit` shell.
@MainActor
final class PokeDexConfiguration: NSObject, DexAppConfiguration, NSMenuItemValidation {
    let databaseResourceName = "pokedex"
    let defaultModuleID = PokeModule.pokemon.moduleID

    private weak var settingsGameVersionPopUp: NSPopUpButton?
    private var settingsObservationTask: Task<Void, Never>?

    var sidebarSections: [DexSidebarSection] {
        PokeModule.Section.allCases.map { section in
            DexSidebarSection(
                title: section.title,
                modules: section.modules.map(\.descriptor)
            )
        }
    }

    var menuExtensions: DexMenuExtensions {
        DexMenuExtensions(
            viewMenuItems: { [weak self] in
                guard let self else { return [] }
                return [self.makeGameVersionMenuItem()]
            },
            helpMenuItems: {
                WikiLinks.shared.makeHelpMenuItems()
            }
        )
    }

    func showAboutPanel() {
        AboutPanel.show()
    }

    func makeAdditionalGeneralSettingsRows() -> [[NSView]] {
        let label = NSTextField(labelWithString: String(localized: "Game Version:"))
        label.alignment = .right

        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        for version in GameVersion.allCases {
            popUp.addItem(withTitle: version.title)
            if let item = popUp.lastItem {
                item.tag = version.rawValue
                if let image = scaledMenuIcon(named: version.iconName) {
                    item.image = image
                }
            }
        }
        popUp.selectItem(withTag: PokeSettings.shared.gameVersion.rawValue)
        popUp.target = self
        popUp.action = #selector(settingsGameVersionChanged(_:))
        settingsGameVersionPopUp = popUp

        settingsObservationTask?.cancel()
        settingsObservationTask = observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
            self?.settingsGameVersionPopUp?.selectItem(withTag: version.rawValue)
        }

        return [[label, popUp]]
    }

    func makeModuleController(for moduleID: DexModuleID, navigator: DexNavigator) -> any DexModuleController {
        guard let module = PokeModule(moduleID: moduleID) else {
            return PlaceholderModuleController(title: moduleID.rawValue)
        }
        return switch module {
        case .pokemon: PokemonModuleController(navigator: navigator)
        case .move: MoveModuleController(navigator: navigator)
        case .ability: AbilityModuleController(navigator: navigator)
        case .item: ItemModuleController(navigator: navigator)
        case .typeEffectiveness: TypeEffectivenessModuleController()
        case .natureEffectiveness: NatureEffectivenessModuleController()
        case .moveEffectiveness: MoveEffectivenessModuleController(navigator: navigator)
        case .speedCalculator: TargetSpeedModuleController(navigator: navigator)
        case .ivCalculator: IVCalculatorModuleController(navigator: navigator)
        case .catchRate: CatchRateModuleController(navigator: navigator)
        case .breedingChain: BreedingChainModuleController(navigator: navigator)
        }
    }

    // MARK: - View ▸ Game Version

    private func makeGameVersionMenuItem() -> NSMenuItem {
        let submenu = NSMenu(title: String(localized: "Game Version"))
        var lastGeneration = 0
        for version in GameVersion.allCases {
            if lastGeneration != 0 && version.generation != lastGeneration {
                submenu.addItem(.separator())
            }
            lastGeneration = version.generation

            let item = NSMenuItem(title: version.title, action: #selector(selectGameVersion(_:)), keyEquivalent: "")
            item.target = self
            item.tag = version.rawValue
            if let image = scaledMenuIcon(named: version.iconName) {
                item.image = image
            }
            submenu.addItem(item)
        }
        let parent = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
        parent.submenu = submenu
        return parent
    }

    private func scaledMenuIcon(named name: String) -> NSImage? {
        guard let image = NSImage(named: name)?.copy() as? NSImage else { return nil }
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    @objc private func selectGameVersion(_ sender: NSMenuItem) {
        if let version = GameVersion(rawValue: sender.tag) {
            PokeSettings.shared.gameVersion = version
        }
    }

    @objc private func settingsGameVersionChanged(_ sender: NSPopUpButton) {
        if let version = GameVersion(rawValue: sender.selectedTag()) {
            PokeSettings.shared.gameVersion = version
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(selectGameVersion(_:)) {
            menuItem.state = menuItem.tag == PokeSettings.shared.gameVersion.rawValue ? .on : .off
        }
        return true
    }
}
