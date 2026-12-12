//
//  CombinationModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Combinations module in one window.
final class CombinationModuleController: ModuleController {
    /// Form `x` has a search over the three items and no filters.
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    /// Form `x`'s grid: number, the result (bold), item A and item B with their icons, the
    /// success rate on its color and the quantity.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .combination,
            table: ListTable<Combination>(
                autosaveName: "CombinationList",
                columns: [
                    .identifier("Number", \.id),
                    TableColumnSpec(
                        id: "Name", title: String(localized: "Result", table: "Dex"), width: 150, minWidth: 80, isHideable: false,
                        cell: { .icon(String(format: "Itm_%04d", $0.resultID), text: $0.result) },
                        areInIncreasingOrder: { $0.result.localizedStandardCompare($1.result) == .orderedAscending },
                        style: { _ in TableCellStyle(isBold: true) }
                    ),
                    .text("ItemA", title: String(localized: "ItemA", table: "Dex"), width: 140, icon: { String(format: "Itm_%04d", $0.itemAID) }, \.itemA),
                    .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140, icon: { String(format: "Itm_%04d", $0.itemBID) }, \.itemB),
                    TableColumnSpec(
                        id: "Success", title: String(localized: "SuccessPercent", table: "Dex"), width: 50, alignment: .right, isMonospacedDigits: true,
                        cell: { .text($0.success) },
                        areInIncreasingOrder: { (Int($0.success.dropLast()) ?? 0) < (Int($1.success.dropLast()) ?? 0) },
                        style: { Combination.successStyle($0.success) }
                    ),
                    TableColumnSpec(
                        id: "Qty", title: String(localized: "Quantity", table: "Dex"), width: 60, alignment: .right, isMonospacedDigits: true,
                        cell: { .text($0.quantity) },
                        areInIncreasingOrder: { $0.quantity.localizedStandardCompare($1.quantity) == .orderedAscending }
                    ),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await Combination.all(in: database, language: language) },
            matches: { combination, state in combination.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Combinations"),
            noMatchesTitle: String(localized: "No Matching Combinations")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .combination, sections: [], context: context, errorTitle: String(localized: "Can’t Load Combination")
    ) { database, language, id throws(DatabaseError) in
        try await Combination.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
