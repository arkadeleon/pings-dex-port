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

    var layout: DexModuleLayout { .singlePane(content: contentViewController) }
    let listState: ListState?

    init(context: DexWindowContext) {
        let state = ListState()
        self.listState = state
        self.contentViewController = CatchRateViewController(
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
