//
//  HornMelodyModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Horn Melodies module in one window.
final class HornMelodyModuleController: ModuleController {
    let listState: ListState?
    private let filters = HornMelodyFilters()
    private let context: DexWindowContext

    /// Form `n`'s grid: number, the four notes, the effect with its durations, and the bonus
    /// effect with its durations. Its two sort buttons become header sorts: the notes sort by
    /// sheet music (`HHSong_ID`), the effect by rank (`HHSongRank_ID`).
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .hornMelody,
            table: ListTable<HornMelody>(autosaveName: "HornMelodyList", columns: Self.columns, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                filters.category.options = try await HornMelodyFilters.categoryOptions(in: database, language: language)
                return try await HornMelody.all(in: database, language: language)
            },
            matches: { [filters] melody, state in filters.matches(melody) && melody.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Horn Melodies"),
            noMatchesTitle: String(localized: "No Matching Melodies")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .hornMelody, sections: HornMelody.sections, context: context, errorTitle: String(localized: "Can’t Load Horn Melody")
    ) { database, language, id throws(DatabaseError) in
        try await HornMelody.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups)
    }

    private static var columns: [TableColumnSpec<HornMelody>] {
        var columns: [TableColumnSpec<HornMelody>] = [.identifier("Number", width: 36, \.id)]
        // Four icon columns with blank headers, as the exe's note image columns.
        for index in 0..<4 {
            columns.append(TableColumnSpec(
                id: "Note\(index + 1)", title: HornNote.name(index + 1), width: 24, minWidth: 24, showsTitle: false,
                cell: { melody in melody.notes[index] > 0 ? .icon(HornNote.iconName(melody.notes[index]), text: "", accessibilityLabel: HornNote.name(melody.notes[index])) : .text("") },
                areInIncreasingOrder: index == 0 ? { $0.id < $1.id } : nil
            ))
        }
        func duration(_ id: String, _ title: String, _ value: @escaping (HornMelody) -> Int) -> TableColumnSpec<HornMelody> {
            .formattedNumber(id, title: title, width: 50, value: { Double(value($0)) }, text: { HornMelody.durationText(value($0)) })
        }
        columns += [
            TableColumnSpec(
                id: "Name", title: String(localized: "RecitalEffect", table: "Dex"), width: 200, minWidth: 80, isHideable: false,
                cell: { .text($0.effect) },
                areInIncreasingOrder: { $0.rankOrder < $1.rankOrder }
            ),
            duration("Duration", String(localized: "Duration", table: "Dex"), \.duration),
            duration("Maestro", String(localized: "Maestro", table: "Dex"), \.maestroDuration),
            .text("BonusEffect", title: String(localized: "BonusRecitalEffect", table: "Dex"), width: 200) { $0.bonusEffect == "---" ? "–" : $0.bonusEffect },
            duration("BonusDuration", String(localized: "Bonus Duration"), \.bonusDuration),
            duration("BonusMaestro", String(localized: "Bonus Maestro"), \.bonusMaestroDuration),
        ]
        return columns
    }
}
