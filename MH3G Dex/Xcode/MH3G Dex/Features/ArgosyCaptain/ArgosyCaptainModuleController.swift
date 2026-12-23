//
//  ArgosyCaptainModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Argosy Captain module in one window, shown as a single full-width table with item links.
final class ArgosyCaptainModuleController: ModuleController {
    let listState: ListState?
    private let type = FilterGroup(title: String(localized: "TypeLabel", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    private let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = {
        let table = ListTable<ArgosyTrade>(autosaveName: "ArgosyCaptainList", columns: ArgosyCaptainColumns.columns, id: \.id)
        table.bindLinks(to: context.navigator) { trade, columnID in
            columnID == "Name" ? Destination(module: .item, entryID: trade.itemID) : nil
        }
        return EntryListViewController(
            .init(
                module: .argosyCaptain,
                table: table,
                load: { [type, location] database, language throws(DatabaseError) in
                    type.options = ArgosyTradeQueries.typeOptions
                    location.options = try await ArgosyTradeQueries.locationOptions(in: database, language: language)
                    return try await ArgosyTradeQueries.all(in: database, language: language)
                },
                matches: { [type, location] trade, state in
                    type.matches(trade.typeID)
                        && location.matches(trade.locationID)
                        && trade.matches { state.matchesSearch($0) }
                },
                loadErrorTitle: String(localized: "Can’t Load Argosy Captain"),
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
        listState = ListState(filterGroups: [type, location])
    }
}

private enum ArgosyCaptainColumns {
    static var columns: [TableColumnSpec<ArgosyTrade>] {
        [
            .identifier("Number", \.id),
            .text("Name", title: String(localized: "Item", table: "Dex"), width: 220, isHideable: false, icon: \.itemIconName, \.itemName),
            .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 100, \.typeText),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 140, \.locationText),
            TableColumnSpec(
                id: "Point",
                title: String(localized: "Point", table: "Dex"),
                width: 64,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.point) },
                areInIncreasingOrder: { $0.pointSortValue < $1.pointSortValue }
            ),
        ]
    }
}
