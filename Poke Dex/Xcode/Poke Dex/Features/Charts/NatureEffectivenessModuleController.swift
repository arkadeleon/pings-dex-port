//
//  NatureEffectivenessModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Nature Effectiveness reference chart to the shared `DexAppKit` shell.
@MainActor
final class NatureEffectivenessModuleController: DexModuleController {
    private let contentViewController: NatureEffectivenessViewController

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    init(database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        let state = ListState()
        self.listState = state
        self.contentViewController = NatureEffectivenessViewController(database: database, listState: state)
    }
}
