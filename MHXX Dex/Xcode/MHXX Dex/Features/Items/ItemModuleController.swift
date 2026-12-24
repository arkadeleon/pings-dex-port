//
//  ItemModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit

/// The Items module in one window.
final class ItemModuleController: ModuleController {
    let listState: ListState?
    private let rarity: FilterGroup
    private let context: DexWindowContext

    /// Form `d`'s grid of icon, name, rarity, carry limit and prices, after a # column as the
    /// other lists have.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .item,
            // "ItemTable": the # column replaced the "ItemList" layout, which lacked it.
            table: ListTable<Item>(
                autosaveName: "ItemTable",
                columns: [
                    .identifier("Number", width: 50, \.id),
                    .text("Name", title: String(localized: "Name", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
                    .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
                    .number("Carry", title: String(localized: "Carry"), width: 50, \.carryLimit),
                    .number("Sell", title: String(localized: "SellPx", table: "Dex"), width: 64, \.sellPrice),
                    .number("Buy", title: String(localized: "BuyPx", table: "Dex"), width: 64, \.buyPrice),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await Item.all(in: database, language: language) },
            matches: { [rarity] item, state in rarity.matches(item.rarity) && state.matchesSearch(item.name) },
            loadErrorTitle: String(localized: "Can’t Load Items"),
            noMatchesTitle: String(localized: "No Matching Items")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .item,
        sections: ItemDetailSection.allCases.map(\.spec),
        context: context,
        errorTitle: String(localized: "Can’t Load Item")
    ) { database, language, id throws(DatabaseError) in
        try await ItemDetailSection.loadDetail(for: id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
        // Form `d` has no filters and `DB_Itm` has no item type, so rarity is the one filter.
        rarity = FilterGroup(
            title: String(localized: "Rare", table: "Dex"),
            kind: .checkboxes,
            options: Item.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
            sortsByName: false
        )
        listState = ListState(filterGroups: [rarity])
    }
}
