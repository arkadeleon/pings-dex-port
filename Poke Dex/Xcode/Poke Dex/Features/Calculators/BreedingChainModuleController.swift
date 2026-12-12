//
//  BreedingChainModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Breeding Chain Calculator (`AppBCC`) to the shared `DexAppKit` shell.
@MainActor
final class BreedingChainModuleController: DexModuleController {
    private let contentViewController: BreedingChainViewController

    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    init(context: DexWindowContext) {
        let state = ListState()
        self.listState = state
        self.contentViewController = BreedingChainViewController(
            navigator: context.navigator,
            listState: state,
            database: context.database,
            settings: context.settings
        )
    }

    func encodeRestorableState() -> Data? {
        contentViewController.encodeRestorableState()
    }

    func restoreState(from data: Data) {
        contentViewController.restoreState(from: data)
    }
}
