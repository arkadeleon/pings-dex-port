//
//  DecorationModuleController.swift
//  MHRS Dex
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
        options: DecorationQuery.slotLevels.map { FilterGroup.Option(value: $0, title: "Lv\($0)") },
        sortsByName: false
    )

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .decoration,
            table: ListTable<Decoration>(
                autosaveName: "DecorationList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Jewel", table: "Dex"), width: 190, isHideable: false, icon: \.iconName, \.name),
                    .formattedNumber("Slot", title: String(localized: "Slot", table: "Dex"), width: 48, value: { Double($0.slot) }, text: \.slotText),
                    .text("Skill", title: String(localized: "Skill", table: "Dex"), width: 160, icon: \.skillIconName, \.skillTreeName),
                    .number("Lv", title: String(localized: "Level"), width: 48, \.skillLevel),
                    .number("Price", title: String(localized: "ProducePx", table: "Dex"), width: 68, \.price),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await DecorationQuery.all(in: database, language: language)
            },
            matches: { [slots] decoration, state in
                slots.matches(decoration.slot)
                    && (state.matchesSearch(decoration.name) || state.matchesSearch(decoration.skillTreeName))
            },
            loadErrorTitle: String(localized: "Can’t Load Decorations"),
            noMatchesTitle: String(localized: "No Matching Decorations")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .decoration,
        sections: DecorationQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Decoration")
    ) { database, language, id throws(DatabaseError) in
        try await DecorationQuery.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [slots])
    }
}
