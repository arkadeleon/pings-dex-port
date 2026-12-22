//
//  CombinationModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Combinations module in one window, shown as a single full-width table with item links.
final class CombinationModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = {
        let table = ListTable<Combination>(
            autosaveName: "CombinationList",
            columns: [
                .identifier("Number", \.id),
                TableColumnSpec(
                    id: "Name",
                    title: String(localized: "Result", table: "Dex"),
                    width: 180,
                    minWidth: 80,
                    isHideable: false,
                    cell: { .icon($0.resultIconName, text: $0.result) },
                    areInIncreasingOrder: { $0.result.localizedStandardCompare($1.result) == .orderedAscending },
                    style: { _ in TableCellStyle(isBold: true) }
                ),
                .text("ItemA", title: String(localized: "ItemA", table: "Dex"), width: 170, icon: \.itemAIconName, \.itemA),
                TableColumnSpec(
                    id: "ItemB",
                    title: String(localized: "ItemB", table: "Dex"),
                    width: 170,
                    cell: { combination in
                        combination.itemBIconName.map { .icon($0, text: combination.itemB) } ?? .text("–")
                    },
                    areInIncreasingOrder: { $0.itemBText.localizedStandardCompare($1.itemBText) == .orderedAscending }
                ),
                TableColumnSpec(
                    id: "Success",
                    title: String(localized: "SuccessPercent", table: "Dex"),
                    width: 54,
                    alignment: .right,
                    isMonospacedDigits: true,
                    cell: { .text($0.success) },
                    areInIncreasingOrder: { (Int($0.success.dropLast()) ?? 0) < (Int($1.success.dropLast()) ?? 0) }
                ),
                .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 54, \.quantity),
            ],
            id: \.id
        )
        table.bindLinks(to: context.navigator) { combination, columnID in
            switch columnID {
            case "Name":
                Destination(module: .item, entryID: combination.resultID)
            case "ItemA":
                Destination(module: .item, entryID: combination.itemAID)
            case "ItemB" where combination.itemBID > 0:
                Destination(module: .item, entryID: combination.itemBID)
            default:
                nil
            }
        }
        return EntryListViewController(
            .init(
                module: .combination,
                table: table,
                load: { database, language throws(DatabaseError) in
                    try await CombinationQuery.all(in: database, language: language)
                },
                matches: { combination, state in
                    combination.matches { state.matchesSearch($0) }
                },
                loadErrorTitle: String(localized: "Can’t Load Combinations"),
                noMatchesTitle: String(localized: "No Matching Combinations")
            ),
            context: context,
            state: listState!
        )
    }()

    var layout: DexModuleLayout {
        .singlePane(content: listViewController, extendsUnderTitlebar: true)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
