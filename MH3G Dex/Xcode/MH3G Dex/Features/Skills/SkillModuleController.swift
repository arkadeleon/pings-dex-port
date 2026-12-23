//
//  SkillModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Skills module in one window: skill trees with their skills, compound skill links,
/// decorations, and armor.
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
                    .text("Name", title: String(localized: "SkillTree", table: "Dex"), width: 150, isHideable: false, \.name),
                    .text("Skills", title: String(localized: "Skill", table: "Dex"), width: 220, \.skillNames),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await SkillTreeQueries.all(in: database, language: language)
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
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .skill,
        sections: SkillTreeQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Skill Tree")
    ) { database, language, id throws(DatabaseError) in
        try await SkillTreeQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
