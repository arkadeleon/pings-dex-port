//
//  ArenaQuestModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Arena Quests module in one window.
final class ArenaQuestModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .arenaQuest,
            table: ListTable<ArenaQuest>(
                autosaveName: "ArenaQuestList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Quest", table: "Dex"), width: 200, isHideable: false, \.name),
                    .text("Location", title: String(localized: "Location", table: "Dex"), width: 100, \.location),
                    .number("Reward", title: String(localized: "Reward", table: "Dex"), width: 60, \.reward),
                    .number("Player", title: String(localized: "Player", table: "Dex"), width: 44, \.players),
                    .formattedNumber("TimeS", title: "S", width: 48, value: { Double($0.timeS) }, text: \.timeSText),
                    .formattedNumber("TimeA", title: "A", width: 48, value: { Double($0.timeA) }, text: \.timeAText),
                    .formattedNumber("TimeB", title: "B", width: 48, value: { Double($0.timeB) }, text: \.timeBText),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await ArenaQuestQueries.all(in: database, language: language)
            },
            matches: { quest, state in state.matchesSearch(quest.name) },
            loadErrorTitle: String(localized: "Can’t Load Arena Quests"),
            noMatchesTitle: String(localized: "No Matching Arena Quests")
        ),
        context: context,
        state: listState!
    )
    private(set) lazy var detailViewController: NSViewController = ArenaQuestDetailViewController(context: context)

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
