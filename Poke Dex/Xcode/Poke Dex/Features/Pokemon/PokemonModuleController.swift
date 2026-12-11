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
final class PokemonModuleController: NSObject, DexModuleController {
    private static let typeCellIdentifier = NSUserInterfaceItemIdentifier("PokemonTypePairCell")

    private let filters = PokemonFilters()
    let listState: ListState?
    private let navigator: DexNavigator
    private var versionObservationTask: Task<Void, Never>?
    private weak var versionPopUp: NSPopUpButton?

    private(set) lazy var listViewController: NSViewController = makeListViewController()

    private(set) lazy var detailViewController: NSViewController = PlaceholderDetailViewController(
        title: PokeModule.pokemon.title
    )

    var toolbarAccessory: ToolbarAccessory? {
        makeVersionToolbarAccessory()
    }

    init(navigator: DexNavigator) {
        self.navigator = navigator
        self.listState = ListState(
            filterGroups: filters.allGroups,
            rangeFilters: filters.allRangeFilters
        )
        super.init()
    }

    deinit {
        versionObservationTask?.cancel()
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
                                    var names: [PokeType: String] = [pokemon.type1: pokemon.type1Name]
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
            navigator: navigator,
            state: listState!,
            database: PokeDatabase.shared
        )
    }

    private func makeVersionToolbarAccessory() -> ToolbarAccessory {
        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        popUp.controlSize = .regular
        for version in GameVersion.allCases {
            popUp.addItem(withTitle: version.title)
            if let item = popUp.lastItem {
                item.tag = version.rawValue
                if let image = NSImage(named: version.iconName)?.copy() as? NSImage {
                    image.size = NSSize(width: 16, height: 16)
                    item.image = image
                }
            }
        }
        popUp.selectItem(withTag: PokeSettings.shared.gameVersion.rawValue)
        popUp.target = self
        popUp.action = #selector(gameVersionChanged(_:))
        popUp.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
        versionPopUp = popUp

        versionObservationTask?.cancel()
        versionObservationTask = observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
            self?.versionPopUp?.selectItem(withTag: version.rawValue)
        }

        let menu = NSMenu(title: String(localized: "Game Version"))
        for version in GameVersion.allCases {
            let item = NSMenuItem(title: version.title, action: #selector(gameVersionMenuSelected(_:)), keyEquivalent: "")
            item.target = self
            item.tag = version.rawValue
            menu.addItem(item)
        }

        return ToolbarAccessory(view: popUp, label: String(localized: "Game Version"), menu: menu)
    }

    @objc private func gameVersionChanged(_ sender: NSPopUpButton) {
        if let version = GameVersion(rawValue: sender.selectedTag()) {
            PokeSettings.shared.gameVersion = version
        }
    }

    @objc private func gameVersionMenuSelected(_ sender: NSMenuItem) {
        if let version = GameVersion(rawValue: sender.tag) {
            PokeSettings.shared.gameVersion = version
        }
    }
}

/// Temporary detail placeholder for Phase 3 until Phase 4 adds `PokemonDetailViewController`.
@MainActor
private final class PlaceholderDetailViewController: NSViewController {
    private let moduleTitle: String

    init(title: String) {
        self.moduleTitle = title
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = EmptyStateView(title: moduleTitle)
    }
}
