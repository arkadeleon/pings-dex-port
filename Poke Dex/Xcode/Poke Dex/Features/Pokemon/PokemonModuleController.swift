//
//  PokemonModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// The Pokémon module in one window: sortable/filterable list of all 1,051 forms + detail pane.
@MainActor
final class PokemonModuleController: DexModuleController {
    private static let typeCellIdentifier = NSUserInterfaceItemIdentifier("PokemonTypePairCell")

    private let filters = PokemonFilters()
    let listState: ListState?
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = makeListViewController()

    private(set) lazy var detailViewController: NSViewController = PokemonDetailViewController(
        navigator: context.navigator,
        settings: context.settings,
        database: context.database
    )

    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }

    init(context: DexWindowContext) {
        self.context = context
        self.listState = ListState(
            filterGroups: filters.allGroups,
            rangeFilters: filters.allRangeFilters
        )
    }

    private func makeListViewController() -> NSViewController {
        EntryListViewController(
            .init(
                module: .pokemon,
                table: ListTable<Pokemon>(
                    autosaveName: "PokemonList",
                    columns: [
                        .identifier("DexNumber", title: "#", width: 46, \.nationalDexNumber),
                        .text(
                            "Name",
                            title: String(localized: "Pokemon", table: "Dex"),
                            width: 190,
                            isHideable: false,
                            icon: \.iconName,
                            \.displayName
                        ),
                        TableColumnSpec<Pokemon>(
                            id: "Types",
                            title: String(localized: "TypeLabel", table: "Dex"),
                            width: 124,
                            minWidth: 116,
                            cell: { pokemon in
                                .custom(text: pokemon.typesSummary) { tableView in
                                    let view = (tableView.makeView(withIdentifier: Self.typeCellIdentifier, owner: nil) as? TypeBadgePairView)
                                        ?? {
                                            let created = TypeBadgePairView()
                                            created.identifier = Self.typeCellIdentifier
                                            return created
                                        }()
                                    var names: [PokeType : String] = [pokemon.type1: pokemon.type1Name]
                                    if let t2 = pokemon.type2, let t2Name = pokemon.type2Name {
                                        names[t2] = t2Name
                                    }
                                    view.configure(primary: pokemon.type1, secondary: pokemon.type2, names: names)
                                    return view
                                }
                            },
                            areInIncreasingOrder: { lhs, rhs in
                                if lhs.type1.rawValue != rhs.type1.rawValue {
                                    return lhs.type1.rawValue < rhs.type1.rawValue
                                }
                                return (lhs.type2?.rawValue ?? 0) < (rhs.type2?.rawValue ?? 0)
                            }
                        ),
                        .number("Total", title: String(localized: "TTL", table: "Dex"), width: 48, \.baseStats.total),
                        .number("HP", title: String(localized: "HP", table: "Dex"), width: 44, \.baseStats.hp),
                        .number("ATK", title: String(localized: "ATK", table: "Dex"), width: 44, \.baseStats.attack),
                        .number("DEF", title: String(localized: "DEF", table: "Dex"), width: 44, \.baseStats.defense),
                        .number("SPATK", title: String(localized: "SPATK", table: "Dex"), width: 48, \.baseStats.spAttack),
                        .number("SPDEF", title: String(localized: "SPDEF", table: "Dex"), width: 48, \.baseStats.spDefense),
                        .number("SPD", title: String(localized: "SPD", table: "Dex"), width: 44, \.baseStats.speed),
                        TableColumnSpec<Pokemon>(
                            id: "Abilities",
                            title: String(localized: "Ability", table: "Dex"),
                            width: 170,
                            minWidth: 90,
                            isHiddenByDefault: true,
                            cell: { .text($0.abilitiesSummary) },
                            areInIncreasingOrder: { $0.abilitiesSummary.localizedStandardCompare($1.abilitiesSummary) == .orderedAscending }
                        ),
                        TableColumnSpec<Pokemon>(
                            id: "EggGroups",
                            title: String(localized: "EggGroup", table: "Dex"),
                            width: 120,
                            minWidth: 80,
                            isHiddenByDefault: true,
                            cell: { .text($0.eggGroupsSummary) },
                            areInIncreasingOrder: { $0.eggGroupsSummary.localizedStandardCompare($1.eggGroupsSummary) == .orderedAscending }
                        ),
                        TableColumnSpec<Pokemon>(
                            id: "Generation",
                            title: String(localized: "Generation", table: "Dex"),
                            width: 68,
                            minWidth: 48,
                            isHiddenByDefault: true,
                            cell: { .text($0.generationTitle) },
                            areInIncreasingOrder: { $0.generation < $1.generation }
                        ),
                        TableColumnSpec<Pokemon>(
                            id: "Species",
                            title: String(localized: "Species", table: "Dex"),
                            width: 110,
                            minWidth: 70,
                            isHiddenByDefault: true,
                            cell: { .text($0.species) },
                            areInIncreasingOrder: { $0.species.localizedStandardCompare($1.species) == .orderedAscending }
                        ),
                        TableColumnSpec<Pokemon>(
                            id: "Color",
                            title: String(localized: "Color", table: "Dex"),
                            width: 72,
                            minWidth: 50,
                            isHiddenByDefault: true,
                            cell: { .text($0.color) },
                            areInIncreasingOrder: { $0.color.localizedStandardCompare($1.color) == .orderedAscending }
                        ),
                        TableColumnSpec<Pokemon>(
                            id: "GenderRatio",
                            title: String(localized: "GenderRatio", table: "Dex"),
                            width: 72,
                            minWidth: 54,
                            isHiddenByDefault: true,
                            cell: { .text($0.genderRatio) },
                            areInIncreasingOrder: { $0.genderRatioID < $1.genderRatioID }
                        ),
                    ],
                    id: \.id
                ),
                load: { [filters] database, language throws(DatabaseError) in
                    let list = try await Pokemon.all(in: database, language: language)
                    await MainActor.run {
                        filters.updateOptions(from: list)
                    }
                    return list
                },
                matches: { [filters] pokemon, state in
                    filters.matches(pokemon, state: state)
                },
                loadErrorTitle: String(localized: "Can’t Load Pokémon"),
                noMatchesTitle: String(localized: "No Matching Pokémon")
            ),
            context: context,
            state: listState!
        )
    }
}
