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

    var listViewController: NSViewController { contentViewController }
    let detailViewController: NSViewController = NoSelectionViewController()
    var layout: DexModuleLayout { .singlePane(content: contentViewController) }

    init(database: Result<Database, DatabaseError> = PokeDatabase.shared) {
        self.contentViewController = TypeEffectivenessViewController(database: database)
    }
}
