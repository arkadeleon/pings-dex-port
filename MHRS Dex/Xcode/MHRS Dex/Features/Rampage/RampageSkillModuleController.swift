//
//  RampageSkillModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Rampage Skills module in one window.
final class RampageSkillModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .rampageSkill,
            table: ListTable<RampageSkill>(
                autosaveName: "RampageSkillList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "MHRRampageSkill", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
                    .text("Description", title: String(localized: "Description"), width: 280, \.description),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await RampageSkillQuery.all(in: database, language: language)
            },
            matches: { skill, state in
                state.matchesSearch(skill.name) || state.matchesSearch(skill.description)
            },
            loadErrorTitle: String(localized: "Can’t Load Rampage Skills"),
            noMatchesTitle: String(localized: "No Matching Rampage Skills")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .rampageSkill,
        sections: RampageSkillQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Rampage Skill")
    ) { database, language, id throws(DatabaseError) in
        try await RampageSkillQuery.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
