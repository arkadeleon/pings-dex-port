//
//  ArenaQuestModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit
import DexAppKit

/// The Arena Quests module in one window.
final class ArenaQuestModuleController: ModuleController {
    /// Form `h` has no search or filters; the list adds a name search.
    let listState: ListState? = ListState()
    private let navigator: Navigator

    /// Form `h`'s grid: number, board icon and name, location, reward, players and the S, A
    /// and B clear times.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .arenaQuest,
            table: ListTable<ArenaQuest>(
                autosaveName: "ArenaQuestList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Quest", table: "Dex"), width: 200, isHideable: false, icon: \.boardIconName, \.name),
                    .text("Location", title: String(localized: "Location", table: "Dex"), width: 100, \.location),
                    .number("Reward", title: String(localized: "Reward", table: "Dex"), width: 60, \.reward),
                    .number("Player", title: String(localized: "Player", table: "Dex"), width: 44, \.players),
                    Self.time("TimeS", "S", \.timeS),
                    Self.time("TimeA", "A", \.timeA),
                    Self.time("TimeB", "B", \.timeB),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await ArenaQuest.all(in: database, language: language) },
            matches: { quest, state in state.matchesSearch(quest.name) },
            loadErrorTitle: String(localized: "Can’t Load Arena Quests"),
            noMatchesTitle: String(localized: "No Matching Arena Quests")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = ArenaQuestDetailViewController(navigator: navigator)

    init(navigator: Navigator) {
        self.navigator = navigator
    }

    /// A clear time such as "5:00", sorted by its length in seconds.
    private static func time(_ id: String, _ title: String, _ text: @escaping (ArenaQuest) -> String) -> TableColumnSpec<ArenaQuest> {
        func seconds(_ time: String) -> Int {
            time.split(separator: ":").reduce(0) { $0 * 60 + (Int($1) ?? 0) }
        }
        return .formattedNumber(id, title: title, width: 48, value: { Double(seconds(text($0))) }, text: text)
    }
}
