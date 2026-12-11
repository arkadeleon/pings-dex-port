//
//  AbilityModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// The Abilities module in one window: sortable/filterable list of all 233 abilities + detail pane.
@MainActor
final class AbilityModuleController: DexModuleController {
    private enum SectionID {
        static let slot1 = "slot1"
        static let slot2 = "slot2"
        static let hidden = "hidden"
    }

    private let filters = AbilityFilters()
    let listState: ListState?
    private let navigator: DexNavigator

    private(set) lazy var listViewController: NSViewController = makeListViewController()
    private(set) lazy var detailViewController: NSViewController = makeDetailViewController()
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }

    init(navigator: DexNavigator) {
        self.navigator = navigator
        self.listState = ListState(filterGroups: filters.allGroups)
    }

    private func makeListViewController() -> NSViewController {
        EntryListViewController(
            .init(
                module: .ability,
                table: ListTable<Ability>(
                    autosaveName: "AbilityList",
                    columns: [
                        .identifier("AbilityID", title: "#", width: 44, \.id),
                        .text(
                            "Name",
                            title: String(localized: "Ability", table: "Dex"),
                            width: 150,
                            isHideable: false,
                            \.name
                        ),
                        TableColumnSpec<Ability>(
                            id: "Generation",
                            title: String(localized: "Generation", table: "Dex"),
                            width: 58,
                            minWidth: 46,
                            cell: { .text($0.generationTitle) },
                            areInIncreasingOrder: { $0.generation < $1.generation }
                        ),
                        .text(
                            "Trigger",
                            title: String(localized: "Trigger", table: "Dex"),
                            width: 92,
                            \.triggerName
                        ),
                        .text(
                            "Target",
                            title: String(localized: "Target", table: "Dex"),
                            width: 84,
                            \.targetName
                        ),
                        .text(
                            "EffectOn",
                            title: String(localized: "EffectOn", table: "Dex"),
                            width: 84,
                            \.effectOnName
                        ),
                        .text(
                            "Description",
                            title: String(localized: "Description", table: "Dex"),
                            width: 260,
                            \.description
                        ),
                    ],
                    id: \.id
                ),
                load: { [filters] database, language throws(DatabaseError) in
                    let list = try await Ability.all(in: database, language: language)
                    await MainActor.run {
                        filters.updateOptions(from: list)
                    }
                    return list
                },
                matches: { [filters] ability, state in
                    filters.matches(ability, state: state)
                },
                loadErrorTitle: String(localized: "Can’t Load Abilities"),
                noMatchesTitle: String(localized: "No Matching Abilities")
            ),
            navigator: navigator,
            state: listState!,
            database: PokeDatabase.shared
        )
    }

    private func makeDetailViewController() -> NSViewController {
        let bearerColumns: [DetailColumn] = [
            .number("DexNo", title: "#", width: 46),
            .name("Pokemon", title: String(localized: "Pokemon", table: "Dex"), width: 180),
            .text("Type1", title: String(localized: "TypeLabel", table: "Dex"), width: 72),
            .text("Type2", title: "", width: 72),
        ]

        let sections: [DetailSectionSpec] = [
            DetailSectionSpec(
                id: SectionID.slot1,
                title: String(localized: "Ability1", table: "Dex"),
                columns: bearerColumns,
                autosaveName: "AbilityDetailSlot1"
            ),
            DetailSectionSpec(
                id: SectionID.slot2,
                title: String(localized: "Ability2", table: "Dex"),
                columns: bearerColumns,
                autosaveName: "AbilityDetailSlot2"
            ),
            DetailSectionSpec(
                id: SectionID.hidden,
                title: String(localized: "AbilityH", table: "Dex"),
                columns: bearerColumns,
                autosaveName: "AbilityDetailHidden"
            ),
        ]

        return EntryDetailViewController(
            moduleID: PokeModule.ability.moduleID,
            sections: sections,
            navigator: navigator,
            errorTitle: String(localized: "Can’t Load Ability"),
            database: PokeDatabase.shared
        ) { database, language, abilityID throws(DatabaseError) in
            guard let ability = try await Ability.load(id: abilityID, in: database, language: language) else {
                return nil
            }
            let bearers = try await AbilityBearer.load(abilityID: abilityID, in: database, language: language)

            var slot1Bearers: [AbilityBearer] = []
            var slot2Bearers: [AbilityBearer] = []
            var hiddenBearers: [AbilityBearer] = []

            for bearer in bearers {
                switch bearer.slot {
                case .slot1: slot1Bearers.append(bearer)
                case .slot2: slot2Bearers.append(bearer)
                case .hidden: hiddenBearers.append(bearer)
                }
            }

            return EntryDetail(
                title: ability.name,
                badges: ["#\(ability.id)", ability.generationTitle],
                stats: [
                    (String(localized: "Trigger", table: "Dex"), ability.triggerName),
                    (String(localized: "Target", table: "Dex"), ability.targetName),
                    (String(localized: "EffectOn", table: "Dex"), ability.effectOnName),
                ],
                text: ability.description.isEmpty ? nil : ability.description,
                rows: [
                    SectionID.slot1: Self.makeBearerRows(slot1Bearers),
                    SectionID.slot2: Self.makeBearerRows(slot2Bearers),
                    SectionID.hidden: Self.makeBearerRows(hiddenBearers),
                ]
            )
        }
    }

    private nonisolated static func makeBearerRows(_ bearers: [AbilityBearer]) -> [DetailRow] {
        bearers.enumerated().map { index, bearer in
            var styles: [Int: TableCellStyle] = [
                2: TableCellStyle(background: bearer.type1.dexColor, textColor: bearer.type1.dexForegroundColor, isBold: true),
            ]
            if let type2 = bearer.type2 {
                styles[3] = TableCellStyle(background: type2.dexColor, textColor: type2.dexForegroundColor, isBold: true)
            }
            return DetailRow(
                index: index,
                values: [
                    .number(bearer.nationalDexNumber),
                    .icon(bearer.iconName, bearer.displayName),
                    .text(bearer.type1Name),
                    .text(bearer.type2Name ?? ""),
                ],
                links: [1: DexDestination(module: .pokemon, entryID: bearer.pokemonID)],
                styles: styles
            )
        }
    }
}
