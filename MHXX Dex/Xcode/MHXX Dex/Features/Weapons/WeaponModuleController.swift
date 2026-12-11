//
//  WeaponModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit

/// The Weapons module in one window.
final class WeaponModuleController: ModuleController {
    let listState: ListState?
    private let filters = WeaponFilters()
    private let navigator: Navigator

    private lazy var weaponListViewController = WeaponListViewController(navigator: navigator, state: listState!, filters: filters)
    var listViewController: NSViewController { weaponListViewController }
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = WeaponDetailViewController(navigator: navigator)

    var toolbarAccessory: ToolbarAccessory? {
        ToolbarAccessory(view: weaponListViewController.classControl, label: String(localized: "Weapon Class"), menu: weaponListViewController.classMenu)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
        let state = ListState(filterGroups: filters.groups(for: .greatSword))
        state.onReset = { [filters] in filters.reset() }
        listState = state
    }
}
