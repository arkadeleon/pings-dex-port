//
//  TypeEffectivenessModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane Type Effectiveness reference chart to the shared `DexAppKit` shell.
@MainActor
final class TypeEffectivenessModuleController: DexModuleController {
    private let contentViewController: TypeEffectivenessViewController

    var layout: DexModuleLayout { .singlePane(content: contentViewController, extendsUnderTitlebar: true) }

    init(context: DexWindowContext) {
        self.contentViewController = TypeEffectivenessViewController(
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
