//
//  DecorationModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit

/// The Decorations module in one window.
final class DecorationModuleController: ModuleController {
    let listState: ListState?
    private let navigator: Navigator
    /// Slots, which form `j` doesn't filter by.
    private let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: Decoration.slotCounts.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )

    /// Form `j`'s list: number, decoration, slots, price and its one or two skill trees.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .decoration,
            table: ListTable<Decoration>(
                autosaveName: "DecorationList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Jewel", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.displayName),
                    .number("Slot", title: String(localized: "Slot", table: "Dex"), width: 40, \.slots),
                    .number("Price", title: String(localized: "BuyPx", table: "Dex"), width: 64, \.price),
                    .text("SkillTreeA", title: String(localized: "SkillTreeA", table: "Dex"), width: 110) { $0.skillName(0) },
                    .formattedNumber("PtA", title: String(localized: "Point", table: "Dex"), width: 40, value: { Double($0.skillPoints(0)) }, text: { NumberText.signedOrDash($0.skillPoints(0)) }),
                    .text("SkillTreeB", title: String(localized: "SkillTreeB", table: "Dex"), width: 110) { $0.skillName(1) },
                    .formattedNumber("PtB", title: String(localized: "Point", table: "Dex"), width: 40, value: { Double($0.skillPoints(1)) }, text: { NumberText.signedOrDash($0.skillPoints(1)) }),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await Decoration.all(in: database, language: language) },
            // As form `j`'s `LIKE`: the decoration's name or either skill tree's.
            matches: { [slots] decoration, state in
                slots.matches(decoration.slots)
                    && (state.matchesSearch(decoration.name) || decoration.skills.contains { state.matchesSearch($0.treeName) })
            },
            loadErrorTitle: String(localized: "Can’t Load Decorations"),
            noMatchesTitle: String(localized: "No Matching Decorations")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .decoration, sections: Decoration.sections, navigator: navigator, errorTitle: String(localized: "Can’t Load Decoration")
    ) { database, language, id throws(DatabaseError) in
        try await Decoration.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: [slots])
    }
}
