//
//  MHArmorSetFinderModuleController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// Sidebar module for Armor Set Finder (`Asf`, `Form_Dex_Asf`): criteria & target skill picker in
/// the content list column, and sortable results + live preview in the detail column.
public final class MHArmorSetFinderModuleController: DexModuleController {
    private let state = MHArmorSetFinderState()
    private let criteriaViewController: MHArmorSetFinderCriteriaViewController

    var listViewController: NSViewController { criteriaViewController }
    public let detailViewController: NSViewController
    public var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    public let listState: ListState? = nil

    public init(context: DexWindowContext) {
        criteriaViewController = MHArmorSetFinderCriteriaViewController(
            state: state,
            database: context.database,
            settings: context.settings
        )
        detailViewController = MHArmorSetFinderResultsViewController(
            state: state,
            database: context.database,
            settings: context.settings
        )
    }

    public func encodeRestorableState() -> Data? {
        criteriaViewController.encodeRestorableState()
    }

    public func restoreState(from data: Data) {
        criteriaViewController.restoreState(from: data)
    }
}
