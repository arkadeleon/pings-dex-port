//
//  CatchRateModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Catch Rate Calculator (`AppCRC`) to the shared `DexAppKit` shell.
@MainActor
final class CatchRateModuleController: DexModuleController {
    private let contentViewController: CatchRateViewController

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    init(navigator: DexNavigator, database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        let state = ListState()
        self.listState = state
        self.contentViewController = CatchRateViewController(
            navigator: navigator,
            listState: state,
            database: database
        )
    }
}
