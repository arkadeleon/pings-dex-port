//
//  HornMelodyModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Horn Melodies module in one window.
final class HornMelodyModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .hornMelody,
            table: ListTable<HornMelody>(autosaveName: "HornMelodyList", columns: HornMelodyColumns.all, id: \.id),
            load: { database, language throws(DatabaseError) in
                try await HornMelodyQuery.all(in: database, language: language)
            },
            matches: { melody, state in
                melody.matches { state.matchesSearch($0) }
            },
            loadErrorTitle: String(localized: "Can’t Load Horn Melodies"),
            noMatchesTitle: String(localized: "No Matching Melodies")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .hornMelody,
        sections: HornMelodyDetail.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Horn Melody")
    ) { database, language, id throws(DatabaseError) in
        try await HornMelodyDetail.load(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}

private enum HornMelodyColumns {
    static var all: [TableColumnSpec<HornMelody>] {
        [
            .identifier("Number", width: 40, \.id),
            .text("Name", title: String(localized: "HornSong", table: "Dex"), width: 200, isHideable: false, \.name),
            .formattedNumber("Duration", title: String(localized: "Duration"), width: 64, value: { Double($0.duration) }, text: \.durationText),
            .text("Description", title: String(localized: "Description"), width: 320, \.description),
        ]
    }
}
