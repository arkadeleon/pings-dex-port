//
//  RiseArmorSetFinderModuleController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// Sidebar module for Armor Set Finder (`Asf`): criteria & target skill picker in
/// the content list column, and sortable results + live preview in the detail column.
public final class RiseArmorSetFinderModuleController: DexModuleController {
    private let state = RiseArmorSetFinderState()
    private let criteriaViewController: RiseArmorSetFinderCriteriaViewController

    var listViewController: NSViewController { criteriaViewController }
    let detailViewController: NSViewController
    public var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    public let listState: ListState? = nil

    public init(context: DexWindowContext) {
        criteriaViewController = RiseArmorSetFinderCriteriaViewController(
            state: state,
            database: context.database,
            settings: context.settings
        )
        detailViewController = RiseArmorSetFinderResultsViewController(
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
