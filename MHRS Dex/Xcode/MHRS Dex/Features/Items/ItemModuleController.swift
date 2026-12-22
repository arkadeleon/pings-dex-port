//
//  ItemModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Items module in one window.
final class ItemModuleController: ModuleController {
    let listState: ListState?
    private let category: FilterGroup
    private let rarity: FilterGroup
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .item,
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
            load: { database, language throws(DatabaseError) in
                try await ItemQuery.all(in: database, language: language)
            },
            matches: { [category, rarity] item, state in
                category.matches(item.type) && rarity.matches(item.rarity) && state.matchesSearch(item.name)
            },
            loadErrorTitle: String(localized: "Can’t Load Items"),
            noMatchesTitle: String(localized: "No Matching Items")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .item,
        sections: ItemDetailSection.allCases.map(\.spec),
        context: context,
        errorTitle: String(localized: "Can’t Load Item")
    ) { database, language, id throws(DatabaseError) in
        try await ItemDetailSection.loadDetail(for: id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        category = FilterGroup(
            title: String(localized: "TypeLabel", table: "Dex"),
            kind: .checkboxes,
            options: Item.Category.allCases.map { FilterGroup.Option(value: $0.rawValue, title: $0.title) },
            sortsByName: false
        )
        rarity = FilterGroup(
            title: String(localized: "Rare", table: "Dex"),
            kind: .checkboxes,
            options: ItemQuery.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
            sortsByName: false
        )
        listState = ListState(filterGroups: [category, rarity])
    }
}
