//
//  DecorationModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Decorations module in one window.
final class DecorationModuleController: ModuleController {
    let listState: ListState?
    private let context: DexWindowContext
    private let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: Decoration.slotCounts.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .decoration,
            table: ListTable<Decoration>(
                autosaveName: "DecorationList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Jewel", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.displayName),
                    .number("Slot", title: String(localized: "Slot", table: "Dex"), width: 40, \.slots),
                    .formattedNumber(
                        "Price",
                        title: String(localized: "ProducePx", table: "Dex"),
                        width: 64,
                        value: { Double(max($0.price, 0)) },
                        text: \.priceText
                    ),
                    .text("SkillTreeA", title: String(localized: "SkillTreeA", table: "Dex"), width: 110) { $0.skillName(0) },
                    .formattedNumber(
                        "PtA",
                        title: String(localized: "Point", table: "Dex"),
                        width: 40,
                        value: { Double($0.skillPoints(0)) },
                        text: { NumberText.signedOrDash($0.skillPoints(0)) }
                    ),
                    .text("SkillTreeB", title: String(localized: "SkillTreeB", table: "Dex"), width: 110) { $0.skillName(1) },
                    .formattedNumber(
                        "PtB",
                        title: String(localized: "Point", table: "Dex"),
                        width: 40,
                        value: { Double($0.skillPoints(1)) },
                        text: { NumberText.signedOrDash($0.skillPoints(1)) }
                    ),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await DecorationQueries.all(in: database, language: language)
            },
            matches: { [slots] decoration, state in
                slots.matches(decoration.slots)
                    && (state.matchesSearch(decoration.name) || decoration.skills.contains { state.matchesSearch($0.treeName) })
            },
            loadErrorTitle: String(localized: "Can’t Load Decorations"),
            noMatchesTitle: String(localized: "No Matching Decorations")
        ),
        context: context,
        state: listState!
    )
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .decoration,
        sections: DecorationQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Decoration")
    ) { database, language, id throws(DatabaseError) in
        try await DecorationQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [slots])
    }
}
