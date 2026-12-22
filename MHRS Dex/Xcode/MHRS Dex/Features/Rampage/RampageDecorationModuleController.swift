//
//  RampageDecorationModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Rampage Decorations module in one window.
final class RampageDecorationModuleController: ModuleController {
    let listState: ListState?
    private let context: DexWindowContext
    private let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: RampageDecorationQuery.slotLevels.map { FilterGroup.Option(value: $0, title: "Lv\($0)") },
        sortsByName: false
    )

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .rampageDecoration,
            table: ListTable<RampageDecoration>(
                autosaveName: "RampageDecorationList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "MHRRampageDecoration", table: "Dex"), width: 190, isHideable: false, icon: \.iconName, \.name),
                    .formattedNumber("Slot", title: String(localized: "Slot", table: "Dex"), width: 48, value: { Double($0.slot) }, text: \.slotText),
                    .text("Skill", title: String(localized: "MHRRampageSkill", table: "Dex"), width: 180, icon: \.skillIconName, \.rampageSkillName),
                    .number("Price", title: String(localized: "ProducePx", table: "Dex"), width: 68, \.price),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await RampageDecorationQuery.all(in: database, language: language)
            },
            matches: { [slots] decoration, state in
                slots.matches(decoration.slot)
                    && (state.matchesSearch(decoration.name)
                        || state.matchesSearch(decoration.rampageSkillName)
                        || state.matchesSearch(decoration.rampageSkillDescription))
            },
            loadErrorTitle: String(localized: "Can’t Load Rampage Decorations"),
            noMatchesTitle: String(localized: "No Matching Rampage Decorations")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .rampageDecoration,
        sections: RampageDecorationQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Rampage Decoration")
    ) { database, language, id throws(DatabaseError) in
        try await RampageDecorationQuery.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [slots])
    }
}
