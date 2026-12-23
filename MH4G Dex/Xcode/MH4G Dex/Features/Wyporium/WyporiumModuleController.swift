//
//  WyporiumModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Wyporium Trade module in one window, shown as a single full-width table with item and quest links.
final class WyporiumModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = {
        let table = ListTable<WyporiumTrade>(autosaveName: "WyporiumList", columns: WyporiumColumns.columns, id: \.id)
        table.bindLinks(to: context.navigator) { trade, columnID in
            switch columnID {
            case "Name":
                Destination(module: .item, entryID: trade.itemInID)
            case "ItemOut1":
                Destination(module: .item, entryID: trade.itemOut1ID)
            case "ItemOut2" where trade.itemOut2ID > 0:
                Destination(module: .item, entryID: trade.itemOut2ID)
            case "Quest" where trade.questID > 0:
                Destination(module: .quest, entryID: trade.questID)
            default:
                nil
            }
        }
        return EntryListViewController(
            .init(
                module: .wyporium,
                table: table,
                load: { database, language throws(DatabaseError) in
                    try await WyporiumTradeQueries.all(in: database, language: language)
                },
                matches: { trade, state in trade.matches { state.matchesSearch($0) } },
                loadErrorTitle: String(localized: "Can’t Load Wyporium Trades"),
                noMatchesTitle: String(localized: "No Matching Trades")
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

private enum WyporiumColumns {
    static var columns: [TableColumnSpec<WyporiumTrade>] {
        [
            .identifier("Number", \.id),
            .text("Name", title: String(localized: "ItemIn", table: "Dex"), width: 180, isHideable: false, icon: \.itemInIconName, \.itemIn),
            .text("ItemOut1", title: String(localized: "ItemOut", table: "Dex"), width: 180, icon: \.itemOut1IconName, \.itemOut1),
            TableColumnSpec(
                id: "ItemOut2",
                title: String(localized: "ItemB", table: "Dex"),
                width: 150,
                cell: { trade in
                    trade.itemOut2IconName.map { .icon($0, text: trade.itemOut2) } ?? .text("–")
                },
                areInIncreasingOrder: { $0.itemOut2Text.localizedStandardCompare($1.itemOut2Text) == .orderedAscending }
            ),
            .text("Quest", title: String(localized: "Quest", table: "Dex"), width: 220, \.questText),
        ]
    }
}
