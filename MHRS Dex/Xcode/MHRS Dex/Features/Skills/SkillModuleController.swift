//
//  SkillModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Skills module in one window.
final class SkillModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .skill,
            table: ListTable<SkillTree>(
                autosaveName: "SkillList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Skill", table: "Dex"), width: 170, isHideable: false, icon: \.iconName, \.name),
                    .number("MaxLv", title: String(localized: "Max Level"), width: 64, \.maxLevel),
                    .text("Description", title: String(localized: "Description"), width: 260, \.description),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await SkillTreeQuery.all(in: database, language: language)
            },
            matches: { tree, state in
                tree.matches { state.matchesSearch($0) }
            },
            loadErrorTitle: String(localized: "Can’t Load Skills"),
            noMatchesTitle: String(localized: "No Matching Skills")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .skill,
        sections: SkillTreeQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Skill")
    ) { database, language, id throws(DatabaseError) in
        try await SkillTreeQuery.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
