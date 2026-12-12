//
//  QuestModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/17.
//

import AppKit
import DexAppKit

/// The Quests module in one window.
final class QuestModuleController: ModuleController {
    let listState: ListState?
    private let filters = QuestFilters()
    private let context: DexWindowContext

    /// Form `c`'s grid: number, board and talk icons, level, name, key, type, location, time,
    /// the eight monster slots, fee, then the objective and subquest with their rewards.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .quest,
            table: ListTable<Quest>(autosaveName: "QuestTable", columns: Self.columns, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                filters.setOptions(try await QuestFilterOptions.load(in: database, language: language))
                return try await Quest.all(in: database, language: language)
            },
            matches: { [filters] quest, state in filters.matches(quest) && quest.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Quests"),
            noMatchesTitle: String(localized: "No Matching Quests")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .quest, sections: QuestDetail.sections, context: context, errorTitle: String(localized: "Can’t Load Quest")
    ) { database, language, id throws(DatabaseError) in
        try await QuestDetail.load(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups)
    }

    private static var columns: [TableColumnSpec<Quest>] {
        var columns: [TableColumnSpec<Quest>] = [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "Quest", table: "Dex"), width: 220, isHideable: false, icon: \.boardIconName, \.name),
            // An icon column with a blank header, as the exe's.
            TableColumnSpec(
                id: "Talk", title: String(localized: "Starts from a Conversation"), width: 24, minWidth: 24, showsTitle: false,
                cell: { $0.isTalk ? .icon("QstIcon_8", text: "", accessibilityLabel: String(localized: "Starts from a Conversation")) : .text("") },
                areInIncreasingOrder: { !$0.isTalk && $1.isTalk }
            ),
            TableColumnSpec(
                id: "Level", title: String(localized: "Level", table: "Dex"), width: 70,
                cell: { .text($0.level) },
                areInIncreasingOrder: { $0.levelID < $1.levelID }
            ),
            TableColumnSpec(
                id: "Key", title: String(localized: "Key", table: "Dex"), width: 44,
                cell: { .text($0.key) },
                areInIncreasingOrder: { ($0.keyID < 0 ? 3 : $0.keyID) < ($1.keyID < 0 ? 3 : $1.keyID) }
            ),
            TableColumnSpec(
                id: "Type", title: String(localized: "TypeLabel", table: "Dex"), width: 110,
                cell: { .icon($0.typeIconName, text: $0.type) },
                areInIncreasingOrder: { $0.typeID < $1.typeID }
            ),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 120, \.location),
            .number("Time", title: String(localized: "Time", table: "Dex"), width: 44, \.timeLimit),
        ]
        // Eight icon columns with blank headers: monsters 1–5, then intruders.
        for index in 0..<8 {
            let title = index < 5 ? String(localized: "Monster \(index + 1)") : String(localized: "Intruder \(index - 4)")
            columns.append(TableColumnSpec(
                id: "Monster\(index + 1)", title: title, width: 24, minWidth: 24, showsTitle: false,
                cell: { quest in quest.monsterIconName(index).map { .icon($0, text: "", accessibilityLabel: quest.monsterName(index)) } ?? .text("") },
                areInIncreasingOrder: nil
            ))
        }
        columns += [
            .number("Fee", title: String(localized: "ContractFee", table: "Dex"), width: 60, \.fee),
            .text("Objective", title: String(localized: "Objective", table: "Dex"), width: 220, \.goal),
            .number("Reward", title: String(localized: "Reward", table: "Dex"), width: 64, \.reward),
            .number("HRP", title: "HRP", width: 50, \.hunterRankPoints),
            .text("Subquest", title: String(localized: "Subquest"), width: 220, \.subGoal),
            .number("SubReward", title: String(localized: "SubQuestReward", table: "Dex"), width: 64, \.subReward),
            .number("SubHRP", title: String(localized: "Subquest HRP"), width: 50, \.subHunterRankPoints),
        ]
        return columns
    }
}
