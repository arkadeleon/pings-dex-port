//
//  ArmorSetFinderModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// Sidebar module for Armor Set Finder (`Asf`, `Form_Dex_Asf`): criteria & target skill picker in
/// the content list column, and sortable results + live preview in the detail column.
final class ArmorSetFinderModuleController: ModuleController {
    private let state = ArmorSetFinderState()
    private let criteriaViewController: ArmorSetFinderCriteriaViewController

    var listViewController: NSViewController { criteriaViewController }
    let detailViewController: NSViewController
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    let listState: ListState? = nil

    init(context: DexWindowContext) {
        criteriaViewController = ArmorSetFinderCriteriaViewController(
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

    func encodeRestorableState() -> Data? {
        criteriaViewController.encodeRestorableState()
    }

    func restoreState(from data: Data) {
        criteriaViewController.restoreState(from: data)
    }
}
