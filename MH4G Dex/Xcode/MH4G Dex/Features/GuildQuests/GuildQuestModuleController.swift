//
//  GuildQuestModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Guild Quests module in one window.
final class GuildQuestModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .guildQuest,
            table: ListTable<GuildQuestMonster>(
                autosaveName: "GuildQuestList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Monster", title: String(localized: "Monster", table: "Dex"), width: 200, isHideable: false, icon: \.iconName, \.name),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await GuildQuestQueries.allMonsters(in: database, language: language)
            },
            matches: { monster, state in state.matchesSearch(monster.name) },
            loadErrorTitle: String(localized: "Can’t Load Guild Quests"),
            noMatchesTitle: String(localized: "No Matching Guild Quests")
        ),
        context: context,
        state: listState!
    )
    private(set) lazy var detailViewController: NSViewController = GuildQuestDetailViewController(context: context)

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
