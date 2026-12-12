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

    func makeWindowToolbarAccessory(context: DexWindowContext) -> WindowToolbarAccessory? {
        let popUp = GameVersionPopUpButton()
        popUp.controlSize = .regular
        popUp.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true

        let menu = NSMenu(title: String(localized: "Game Version"))
        for version in GameVersion.allCases {
            let item = NSMenuItem(title: version.title, action: #selector(selectGameVersion(_:)), keyEquivalent: "")
            item.target = self
            item.tag = version.rawValue
            menu.addItem(item)
        }

        let accessory = ToolbarAccessory(
            view: popUp,
            label: String(localized: "Game Version"),
            menu: menu
        )
        return WindowToolbarAccessory(
            accessory: accessory,
            moduleIDs: [
                PokeModule.pokemon.moduleID,
                PokeModule.move.moduleID,
                PokeModule.breedingChain.moduleID,
            ]
        )
    }

    func makeAdditionalGeneralSettingsRows() -> [DexSettingsRow] {
        [
            DexSettingsRow(
                label: String(localized: "Game Version:"),
                control: GameVersionPopUpButton()
            ),
        ]
    }

    func makeModuleController(for moduleID: DexModuleID, context: DexWindowContext) -> any DexModuleController {
        guard let module = PokeModule(moduleID: moduleID) else {
            return PlaceholderModuleController(title: moduleID.rawValue)
        }
        return switch module {
        case .pokemon: PokemonModuleController(context: context)
        case .move: MoveModuleController(context: context)
        case .ability: AbilityModuleController(context: context)
        case .item: ItemModuleController(context: context)
        case .typeEffectiveness: TypeEffectivenessModuleController(context: context)
        case .natureEffectiveness: NatureEffectivenessModuleController(context: context)
        case .moveEffectiveness: MoveEffectivenessModuleController(context: context)
        case .speedCalculator: TargetSpeedModuleController(context: context)
        case .ivCalculator: IVCalculatorModuleController(context: context)
        case .catchRate: CatchRateModuleController(context: context)
        case .breedingChain: BreedingChainModuleController(context: context)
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
            if let image = GameVersionPopUpButton.scaledIcon(named: version.iconName) {
                item.image = image
            }
            submenu.addItem(item)
        }
        let parent = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
        parent.submenu = submenu
        return parent
    }

    @objc private func selectGameVersion(_ sender: NSMenuItem) {
        if let version = GameVersion(rawValue: sender.tag) {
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

/// Self-syncing Game Version pop-up button used in both main window toolbars and General Settings.
@MainActor
private final class GameVersionPopUpButton: NSPopUpButton {
    private var observationTask: Task<Void, Never>?

    init() {
        super.init(frame: .zero, pullsDown: false)
        for version in GameVersion.allCases {
            addItem(withTitle: version.title)
            if let item = lastItem {
                item.tag = version.rawValue
                if let image = Self.scaledIcon(named: version.iconName) {
                    item.image = image
                }
            }
        }
        selectItem(withTag: PokeSettings.shared.gameVersion.rawValue)
        target = self
        action = #selector(selectionChanged(_:))
        observationTask = observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
            self?.selectItem(withTag: version.rawValue)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        observationTask?.cancel()
    }

    static func scaledIcon(named name: String) -> NSImage? {
        guard let image = NSImage(named: name)?.copy() as? NSImage else { return nil }
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    @objc private func selectionChanged(_ sender: NSPopUpButton) {
        if let version = GameVersion(rawValue: sender.selectedTag()) {
            PokeSettings.shared.gameVersion = version
        }
    }
}
