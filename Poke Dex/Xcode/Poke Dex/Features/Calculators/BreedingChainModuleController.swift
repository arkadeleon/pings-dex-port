//
//  BreedingChainModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Breeding Chain Calculator (`AppBCC`) to the shared `DexAppKit` shell,
/// with a `GameVersion` toolbar picker for switching learnset tables (`DB_PM_MV<version>`).
@MainActor
final class BreedingChainModuleController: NSObject, DexModuleController {
    private let contentViewController: BreedingChainViewController
    private var versionObservationTask: Task<Void, Never>?
    private weak var versionPopUp: NSPopUpButton?

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    var toolbarAccessory: ToolbarAccessory? {
        makeVersionToolbarAccessory()
    }

    init(navigator: DexNavigator, database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        let state = ListState()
        self.listState = state
        self.contentViewController = BreedingChainViewController(
            navigator: navigator,
            listState: state,
            database: database
        )
        super.init()
    }

    deinit {
        versionObservationTask?.cancel()
    }

    private func makeVersionToolbarAccessory() -> ToolbarAccessory {
        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        popUp.controlSize = .regular
        for version in GameVersion.allCases {
            popUp.addItem(withTitle: version.title)
            if let item = popUp.lastItem {
                item.tag = version.rawValue
                if let image = NSImage(named: version.iconName)?.copy() as? NSImage {
                    image.size = NSSize(width: 16, height: 16)
                    item.image = image
                }
            }
        }
        popUp.selectItem(withTag: PokeSettings.shared.gameVersion.rawValue)
        popUp.target = self
        popUp.action = #selector(gameVersionChanged(_:))
        popUp.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
        versionPopUp = popUp

        versionObservationTask?.cancel()
        versionObservationTask = observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
            self?.versionPopUp?.selectItem(withTag: version.rawValue)
        }

        let menu = NSMenu(title: String(localized: "Game Version"))
        for version in GameVersion.allCases {
            let item = NSMenuItem(title: version.title, action: #selector(gameVersionMenuSelected(_:)), keyEquivalent: "")
            item.target = self
            item.tag = version.rawValue
            menu.addItem(item)
        }

        return ToolbarAccessory(view: popUp, label: String(localized: "Game Version"), menu: menu)
    }

    @objc private func gameVersionChanged(_ sender: NSPopUpButton) {
        if let version = GameVersion(rawValue: sender.selectedTag()) {
            PokeSettings.shared.gameVersion = version
        }
    }

    @objc private func gameVersionMenuSelected(_ sender: NSMenuItem) {
        if let version = GameVersion(rawValue: sender.tag) {
            PokeSettings.shared.gameVersion = version
        }
    }
}
