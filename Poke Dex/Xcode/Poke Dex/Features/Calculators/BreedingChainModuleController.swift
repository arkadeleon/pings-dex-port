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

    init(navigator: DexNavigator, database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        let state = ListState()
        self.listState = state
        self.contentViewController = BreedingChainViewController(
            navigator: navigator,
            listState: state,
            database: database
        )
    }
}
