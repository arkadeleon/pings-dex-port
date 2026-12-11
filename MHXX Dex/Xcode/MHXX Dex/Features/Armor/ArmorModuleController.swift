//
//  ArmorModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit
import MHDexKit

/// The Armor module in one window.
final class ArmorModuleController: ModuleController {
    let listState: ListState?
    private let filters = ArmorFilters()
    private let navigator: Navigator

    /// Form `q`'s list: number, icon and name, class and gender icons, rarity, slots, defense,
    /// the five resistances on its color ramp, and price.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .armor,
            table: ListTable<Armor>(autosaveName: "ArmorList", columns: Self.columns, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                filters.setSkillTrees(try await ArmorFilters.skillTreeOptions(in: database, language: language))
                return try await Armor.all(in: database, language: language)
            },
            matches: { [filters] armor, state in filters.matches(armor) && state.matchesSearch(armor.name) },
            loadErrorTitle: String(localized: "Can’t Load Armor"),
            noMatchesTitle: String(localized: "No Matching Armor")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = ArmorDetailViewController(navigator: navigator)

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: filters.groups)
    }

    private static var columns: [TableColumnSpec<Armor>] {
        var columns: [TableColumnSpec<Armor>] = [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "Armor", table: "Dex"), width: 200, isHideable: false, icon: \.iconName, \.name),
            // Icon columns with blank headers, as the exe's.
            TableColumnSpec(
                id: "Class", title: String(localized: "BorG", table: "Dex"), width: 24, showsTitle: false,
                cell: { .icon(ArmorWearer.classIconName($0.classRestriction), text: "", accessibilityLabel: ArmorWearer.classTitle($0.classRestriction)) },
                areInIncreasingOrder: { $0.classRestriction < $1.classRestriction }
            ),
            TableColumnSpec(
                id: "Gender", title: String(localized: "Gender", table: "Dex"), width: 24, showsTitle: false,
                cell: { .icon(ArmorWearer.genderIconName($0.genderRestriction), text: "", accessibilityLabel: ArmorWearer.genderTitle($0.genderRestriction)) },
                areInIncreasingOrder: { $0.genderRestriction < $1.genderRestriction }
            ),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("Slot", title: String(localized: "Slot", table: "Dex"), width: 40, \.slots),
            .number("Def", title: String(localized: "Defense", table: "Dex"), width: 44, \.defense),
            .number("MaxDef", title: String(localized: "MaxDefense", table: "Dex"), width: 64, \.maxDefense),
        ]
        for (index, (title, icon)) in zip(ResistanceShade.titles, ResistanceShade.iconNames).enumerated() {
            columns.append(TableColumnSpec(
                id: "Res\(index)", title: title, width: 34, alignment: .right, isMonospacedDigits: true, headerIcon: icon,
                cell: { .text(NumberText.signedOrDash($0.resistances[index])) },
                areInIncreasingOrder: { $0.resistances[index] < $1.resistances[index] },
                style: { ResistanceShade.style(for: $0.resistances[index]) }
            ))
        }
        // The exe's price format is `#,##0`, which shows 0 as "0".
        columns.append(TableColumnSpec(
            id: "Price", title: String(localized: "ProducePx", table: "Dex"), width: 70, alignment: .right, isMonospacedDigits: true,
            cell: { .text($0.price.formatted()) },
            areInIncreasingOrder: { $0.price < $1.price }
        ))
        return columns
    }
}
