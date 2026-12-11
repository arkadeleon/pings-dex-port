//
//  BowgunAmmoModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Bowgun Ammo module in one window: form `k`'s finder. The list shows every bowgun's
/// rounds per load for the ammo whose columns are showing, the filter popover holds the
/// exe's checkbox grid, and the detail is the bowgun's weapon detail.
final class BowgunAmmoModuleController: ModuleController {
    let listState: ListState?
    private let filters = BowgunAmmoFilters()
    private let navigator: Navigator
    private let table = ListTable<BowgunAmmo>(autosaveName: "BowgunAmmoList", columns: BowgunAmmoModuleController.columns, id: \.id)

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .bowgunAmmo,
            table: table,
            load: { database, language throws(DatabaseError) in try await BowgunAmmo.all(in: database, language: language) },
            matches: { [filters] bowgun, state in filters.matches(bowgun) && state.matchesSearch(bowgun.name) },
            loadErrorTitle: String(localized: "Can’t Load Bowguns"),
            noMatchesTitle: String(localized: "No Matching Bowguns")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = WeaponDetailViewController(navigator: navigator, module: .bowgunAmmo)

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: filters.groups)
    }

    func makeFilterViewController() -> NSViewController? {
        BowgunAmmoFilterViewController(filters: filters, isShown: { [table] ammo in
            ammo.levels.contains { level in
                table.tableView.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(ammo.columnID(level: level)))?.isHidden == false
            }
        }, setShown: { [table] ammo, isShown in
            for level in ammo.levels {
                table.tableView.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(ammo.columnID(level: level)))?.isHidden = !isShown
            }
        })
    }

    /// Form `k`'s grid: number, icon and name, then each level's rounds per load under its ammo
    /// item's icon, for the ammo whose Show box is checked. A level with special fire is bold,
    /// and a loadable A01–A17 level whose `Default` is 0 is grey, as the exe paints them.
    private static var columns: [TableColumnSpec<BowgunAmmo>] {
        var columns: [TableColumnSpec<BowgunAmmo>] = [
            .identifier("Number", width: 50, \.id),
            .text("Name", title: String(localized: "Weapon", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
        ]
        for ammo in Ammo.all {
            for (index, level) in ammo.levels.enumerated() {
                let id = ammo.columnID(level: level)
                columns.append(TableColumnSpec(
                    id: id, title: ammo.title(level: level), width: 28, minWidth: 24, alignment: .center, isMonospacedDigits: true,
                    headerIcon: String(format: "Itm_%04d", ammo.itemIDs[index]), isHiddenByDefault: !ammo.isShownByDefault,
                    cell: { bowgun in
                        let quantity = bowgun.loads[id]?.quantity ?? 0
                        return .text(quantity > 0 ? String(quantity) : "–")
                    },
                    areInIncreasingOrder: { ($0.loads[id]?.quantity ?? 0) < ($1.loads[id]?.quantity ?? 0) },
                    style: { bowgun in
                        guard let load = bowgun.loads[id], load.quantity > 0 else { return nil }
                        let isGrey = load.isDefault == false
                        guard isGrey || load.specialQuantity > 0 else { return nil }
                        return TableCellStyle(
                            background: isGrey ? RGBColor(191, 191, 191) : nil,
                            textColor: isGrey ? .black : nil,
                            isBold: load.specialQuantity > 0
                        )
                    }
                ))
            }
        }
        return columns
    }
}
