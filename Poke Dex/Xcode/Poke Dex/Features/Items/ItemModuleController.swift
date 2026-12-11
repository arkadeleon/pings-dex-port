//
//  ItemModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// The Items module in one window: sortable/filterable list of all 728 valid items + detail pane.
@MainActor
final class ItemModuleController: DexModuleController {
    private enum SectionID {
        static let evolutions = "evolutions"
    }

    private let filters = ItemFilters()
    let listState: ListState?
    private let navigator: DexNavigator

    private(set) lazy var listViewController: NSViewController = makeListViewController()
    private(set) lazy var detailViewController: NSViewController = makeDetailViewController()
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }

    init(navigator: DexNavigator) {
        self.navigator = navigator
        self.listState = ListState(
            filterGroups: filters.allGroups,
            rangeFilters: filters.allRangeFilters
        )
    }

    private func makeListViewController() -> NSViewController {
        EntryListViewController(
            .init(
                module: .item,
                table: ListTable<Item>(
                    autosaveName: "ItemList",
                    columns: [
                        .identifier("ItemID", title: "#", width: 44, \.id),
                        TableColumnSpec<Item>(
                            id: "Name",
                            title: String(localized: "Item", table: "Dex"),
                            width: 170,
                            minWidth: 110,
                            isHideable: false,
                            cell: { .icon($0.smallIconName, text: $0.name) },
                            areInIncreasingOrder: { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                        ),
                        TableColumnSpec<Item>(
                            id: "Bag",
                            title: String(localized: "Bag", table: "Dex"),
                            width: 108,
                            minWidth: 74,
                            cell: { .icon($0.bagPocket.iconName, text: $0.bagPocket.title) },
                            areInIncreasingOrder: { $0.bagPocket.rawValue < $1.bagPocket.rawValue }
                        ),
                        TableColumnSpec<Item>(
                            id: "Price",
                            title: String(localized: "Price"),
                            width: 68,
                            minWidth: 50,
                            alignment: .right,
                            isMonospacedDigits: true,
                            cell: { .text($0.formattedPrice) },
                            areInIncreasingOrder: { $0.price < $1.price }
                        ),
                        Self.flagColumn(id: "InBattle", title: String(localized: "In Battle"), width: 64, \.isInBattle),
                        Self.flagColumn(id: "OutBattle", title: String(localized: "Out of Battle"), width: 72, \.isOutBattle),
                        Self.flagColumn(id: "HeldEffect", title: String(localized: "Held"), width: 58, \.isHeldEffect),
                        Self.flagColumn(id: "EvolveRelated", title: String(localized: "Evolution", table: "Dex"), width: 66, \.isEvolveRelated),
                        Self.flagColumn(id: "OneTime", title: String(localized: "One-Time"), width: 66, isHiddenByDefault: true, \.isOneTime),
                        TableColumnSpec<Item>(
                            id: "Generations",
                            title: String(localized: "Generation", table: "Dex"),
                            width: 74,
                            minWidth: 50,
                            isHiddenByDefault: true,
                            cell: { .text($0.generationsSummary) },
                            areInIncreasingOrder: { ($0.generations.min() ?? 99) < ($1.generations.min() ?? 99) }
                        ),
                        TableColumnSpec<Item>(
                            id: "Description",
                            title: String(localized: "Description", table: "Dex"),
                            width: 240,
                            minWidth: 120,
                            isHiddenByDefault: true,
                            cell: { .text($0.description) },
                            areInIncreasingOrder: { $0.description.localizedStandardCompare($1.description) == .orderedAscending }
                        ),
                    ],
                    id: \.id
                ),
                load: { database, language throws(DatabaseError) in
                    try await Item.all(in: database, language: language)
                },
                matches: { [filters] item, state in
                    filters.matches(item, state: state)
                },
                loadErrorTitle: String(localized: "Can’t Load Items"),
                noMatchesTitle: String(localized: "No Matching Items")
            ),
            navigator: navigator,
            state: listState!,
            database: PokeDatabase.shared
        )
    }

    private func makeDetailViewController() -> NSViewController {
        let sections: [DetailSectionSpec] = [
            DetailSectionSpec(
                id: SectionID.evolutions,
                title: String(localized: "Evolution", table: "Dex"),
                columns: [
                    .name("From", title: String(localized: "EvoPre", table: "Dex"), width: 150),
                    .text("Method", title: String(localized: "EvoType", table: "Dex"), width: 190),
                    .name("To", title: String(localized: "EvoPost", table: "Dex"), width: 150),
                ],
                autosaveName: "ItemDetailEvolutions"
            ),
        ]

        return EntryDetailViewController(
            moduleID: PokeModule.item.moduleID,
            sections: sections,
            navigator: navigator,
            errorTitle: String(localized: "Can’t Load Item"),
            database: PokeDatabase.shared
        ) { database, language, itemID throws(DatabaseError) in
            guard let item = try await Item.load(id: itemID, in: database, language: language) else {
                return nil
            }
            let evolutions = try await ItemEvolution.load(itemID: itemID, in: database, language: language)
            let yes = String(localized: "Yes")
            let no = String(localized: "No")

            let evoRows: [DetailRow] = evolutions.enumerated().map { index, evo in
                DetailRow(
                    index: index,
                    values: [
                        .icon(evo.fromIconName, evo.fromDisplayName),
                        .text(evo.method),
                        .icon(evo.toIconName, evo.toDisplayName),
                    ],
                    links: [
                        0: DexDestination(module: .pokemon, entryID: evo.fromID),
                        2: DexDestination(module: .pokemon, entryID: evo.toID),
                    ]
                )
            }

            return EntryDetail(
                iconName: item.smallIconName,
                title: item.name,
                badges: ["#\(item.id)", item.bagPocket.title],
                stats: [
                    (String(localized: "Buy Price"), item.formattedPrice),
                    (String(localized: "Sell Price"), item.formattedSellPrice),
                    (String(localized: "Generation", table: "Dex"), item.generationsSummary),
                    (String(localized: "IsInBattle", table: "Dex"), item.isInBattle ? yes : no),
                    (String(localized: "Usable Out of Battle"), item.isOutBattle ? yes : no),
                    (String(localized: "IsOneTime", table: "Dex"), item.isOneTime ? yes : no),
                    (String(localized: "IsHeldEffect", table: "Dex"), item.isHeldEffect ? yes : no),
                    (String(localized: "IsEvolveRelated", table: "Dex"), item.isEvolveRelated ? yes : no),
                ],
                pictures: [(item.artworkName, nil)],
                text: item.description.isEmpty ? nil : item.description,
                rows: [SectionID.evolutions: evoRows]
            )
        }
    }

    private static func flagColumn(
        id: String,
        title: String,
        width: CGFloat,
        isHiddenByDefault: Bool = false,
        _ keyPath: KeyPath<Item, Bool> & Sendable
    ) -> TableColumnSpec<Item> {
        TableColumnSpec<Item>(
            id: id,
            title: title,
            width: width,
            minWidth: 44,
            alignment: .center,
            isHiddenByDefault: isHiddenByDefault,
            cell: { .text($0[keyPath: keyPath] ? "✓" : "–") },
            areInIncreasingOrder: { ($0[keyPath: keyPath] ? 1 : 0) < ($1[keyPath: keyPath] ? 1 : 0) }
        )
    }
}
