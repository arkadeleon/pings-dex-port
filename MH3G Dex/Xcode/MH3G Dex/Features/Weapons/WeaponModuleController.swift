//
//  WeaponModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Weapons module in one window.
final class WeaponModuleController: ModuleController {
    let listState: ListState?
    private let filters = WeaponFilters()
    private let context: DexWindowContext

    private lazy var weaponListViewController = WeaponListViewController(context: context, state: listState!, filters: filters)
    private(set) lazy var detailViewController: NSViewController = WeaponDetailViewController(context: context)

    var listViewController: NSViewController {
        weaponListViewController
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    var toolbarAccessory: ToolbarAccessory? {
        ToolbarAccessory(
            view: weaponListViewController.classControl,
            label: String(localized: "Weapon Class"),
            menu: weaponListViewController.classMenu
        )
    }

    init(context: DexWindowContext) {
        self.context = context
        let state = ListState(filterGroups: filters.groups(for: .greatSword))
        state.onReset = { [filters] in filters.reset() }
        listState = state
    }

    func encodeRestorableState() -> Data? {
        weaponListViewController.encodeRestorableState()
    }

    func restoreState(from data: Data) {
        weaponListViewController.restoreState(from: data)
    }
}
