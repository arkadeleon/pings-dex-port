//
//  ArmorSetFinderModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/12/10.
//

import AppKit
import DexAppKit

/// Sidebar module for Armor Set Finder (`Asf`, form `r`): criteria & target skill picker in
/// the content list column, and sortable results + live preview in the detail column.
final class ArmorSetFinderModuleController: ModuleController {
    private let state = ArmorSetFinderState()

    let listViewController: NSViewController
    let detailViewController: NSViewController
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    let listState: ListState? = nil

    init(context: DexWindowContext) {
        listViewController = ArmorSetFinderCriteriaViewController(
            state: state,
            database: context.database,
            settings: context.settings
        )
        detailViewController = ArmorSetFinderResultsViewController(
            state: state,
            database: context.database,
            settings: context.settings
        )
    }
}
