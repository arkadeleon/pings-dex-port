//
//  TargetSpeedModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Target Speed Calculator (`AppTSC`) to the shared `DexAppKit` shell.
@MainActor
final class TargetSpeedModuleController: DexModuleController {
    private let contentViewController: TargetSpeedViewController

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    init(navigator: DexNavigator, database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        let state = ListState()
        self.listState = state
        self.contentViewController = TargetSpeedViewController(
            navigator: navigator,
            listState: state,
            database: database
        )
    }
}
