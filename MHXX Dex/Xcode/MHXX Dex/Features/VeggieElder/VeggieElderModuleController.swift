//
//  VeggieElderModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Veggie Elder module in one window.
final class VeggieElderModuleController: ModuleController {
    /// Form `l` has a search over both items and no filters.
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    /// Form `l`'s grid: number, the item the elder gives and the one he takes, with their
    /// icons, the probability and the location.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .veggieElder,
            table: ListTable<VeggieElderTrade>(
                autosaveName: "VeggieElderList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "ItemOut", table: "Dex"), width: 150, isHideable: false, icon: { String(format: "Itm_%04d", $0.itemOutID) }, \.itemOut),
                    .text("ItemIn", title: String(localized: "ItemIn", table: "Dex"), width: 150, icon: { $0.itemInID > 0 ? String(format: "Itm_%04d", $0.itemInID) : "" }, \.itemInText),
                    .formattedNumber("Pct", title: String(localized: "Probability", table: "Dex"), width: 50, value: \.chance, text: { NumberText.percentOrDash($0.chance) }),
                    .text("Location", title: String(localized: "Location", table: "Dex"), width: 110, \.locationText),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await VeggieElderTrade.all(in: database, language: language) },
            matches: { trade, state in trade.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Veggie Elder Trades"),
            noMatchesTitle: String(localized: "No Matching Trades")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .veggieElder, sections: [], context: context, errorTitle: String(localized: "Can’t Load Trade")
    ) { database, language, id throws(DatabaseError) in
        try await VeggieElderTrade.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
