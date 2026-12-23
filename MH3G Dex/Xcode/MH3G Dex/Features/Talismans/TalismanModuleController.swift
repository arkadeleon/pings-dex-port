//
//  TalismanModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Talisman Charm Table Search module in one window.
final class TalismanModuleController: ModuleController {
    let listState: ListState?
    private let filters = TalismanFilters()
    private let context: DexWindowContext

    private lazy var searchViewController = TalismanSearchViewController(
        context: context,
        state: listState!,
        filters: filters
    )

    var layout: DexModuleLayout {
        .singlePane(content: searchViewController, extendsUnderTitlebar: true)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups, rangeFilters: filters.ranges)
    }
}
