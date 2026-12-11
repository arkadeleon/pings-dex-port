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

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }

    init(navigator: DexNavigator, database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        self.contentViewController = IVCalculatorViewController(navigator: navigator, database: database)
    }
}
