//
//  SkillModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit

/// The Skills module in one window: skill trees, with their skills, decorations and armor.
final class SkillModuleController: ModuleController {
    /// Form `e` has a search and no filters.
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    /// The skill trees, each with its skills' names. Form `e` lists skills one per row; the
    /// port lists their trees, which armor and decorations link to, and shows the skills in
    /// the detail.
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
            load: { database, language throws(DatabaseError) in try await SkillTree.all(in: database, language: language) },
            matches: { tree, state in tree.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Skills"),
            noMatchesTitle: String(localized: "No Matching Skills")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .skill, sections: SkillTree.sections, context: context, errorTitle: String(localized: "Can’t Load Skill Tree")
    ) { database, language, id throws(DatabaseError) in
        try await SkillTree.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
