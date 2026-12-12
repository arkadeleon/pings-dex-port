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

    var layout: DexModuleLayout { .singlePane(content: contentViewController, extendsUnderTitlebar: true) }
    let listState: ListState?

    init(context: DexWindowContext) {
        let state = ListState()
        self.listState = state
        self.contentViewController = NatureEffectivenessViewController(
            database: context.database,
            listState: state,
            settings: context.settings
        )
    }
}
