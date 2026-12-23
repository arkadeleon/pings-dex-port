//
//  VeggieElderModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Veggie Elder module in one window, shown as a single full-width table with item and location links.
final class VeggieElderModuleController: ModuleController {
    let listState: ListState?
    private let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = {
        let table = ListTable<VeggieElderTrade>(autosaveName: "VeggieElderList", columns: VeggieElderColumns.columns, id: \.id)
        table.bindLinks(to: context.navigator) { trade, columnID in
            switch columnID {
            case "Name":
                Destination(module: .item, entryID: trade.itemInID)
            case "ItemOut" where trade.itemOutID > 0:
                Destination(module: .item, entryID: trade.itemOutID)
            case "Location" where (1...Location.lastListedID).contains(trade.locationID):
                Destination(module: .location, entryID: trade.locationID)
            default:
                nil
            }
        }
        return EntryListViewController(
            .init(
                module: .veggieElder,
                table: table,
                load: { [location] database, language throws(DatabaseError) in
                    location.options = try await VeggieElderQueries.locationOptions(in: database, language: language)
                    return try await VeggieElderQueries.all(in: database, language: language)
                },
                matches: { [location] trade, state in location.matches(trade.locationID) && trade.matches { state.matchesSearch($0) } },
                loadErrorTitle: String(localized: "Can’t Load Veggie Elder Trades"),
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
        listState = ListState(filterGroups: [location])
    }
}

private enum VeggieElderColumns {
    static var columns: [TableColumnSpec<VeggieElderTrade>] {
        [
            .identifier("Number", \.id),
            .text("Name", title: String(localized: "ItemIn", table: "Dex"), width: 180, isHideable: false, icon: \.itemInIconName, \.itemIn),
            TableColumnSpec(
                id: "ItemOut",
                title: String(localized: "ItemOut", table: "Dex"),
                width: 180,
                cell: { trade in
                    trade.itemOutIconName.map { .icon($0, text: trade.itemOut) } ?? .text("–")
                },
                areInIncreasingOrder: { $0.itemOutText.localizedStandardCompare($1.itemOutText) == .orderedAscending }
            ),
            .formattedNumber(
                "Pct",
                title: String(localized: "Probability", table: "Dex"),
                width: 60,
                value: \.chance,
                text: { NumberText.percentOrDash($0.chance) }
            ),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 140, \.locationText),
        ]
    }
}
