//
//  IVCalculatorModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Connects the single-pane IV Calculator (`AppIVC`) to the shared `DexAppKit` shell.
@MainActor
final class IVCalculatorModuleController: DexModuleController {
    private let contentViewController: IVCalculatorViewController

    var layout: DexModuleLayout { .singlePane(content: contentViewController, extendsUnderTitlebar: true) }

    init(context: DexWindowContext) {
        self.contentViewController = IVCalculatorViewController(
            navigator: context.navigator,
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
