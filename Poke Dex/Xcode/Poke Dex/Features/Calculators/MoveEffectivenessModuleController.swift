//
//  MoveEffectivenessModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Move Effectiveness Calculator (`AppMEC`) to the shared `DexAppKit` shell.
@MainActor
final class MoveEffectivenessModuleController: DexModuleController {
    private let contentViewController: MoveEffectivenessViewController

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    init(navigator: DexNavigator, database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        let state = ListState()
        self.listState = state
        self.contentViewController = MoveEffectivenessViewController(
            navigator: navigator,
            listState: state,
            database: database
        )
    }
}
