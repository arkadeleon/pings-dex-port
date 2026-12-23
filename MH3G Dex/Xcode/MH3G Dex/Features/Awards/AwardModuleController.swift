//
//  AwardModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Awards module in one window, shown as a single full-width table.
final class AwardModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .award,
            table: ListTable<Award>(autosaveName: "AwardList", columns: AwardColumns.columns, id: \.id),
            load: { database, language throws(DatabaseError) in
                try await AwardQueries.all(in: database, language: language)
            },
            matches: { award, state in award.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Awards"),
            noMatchesTitle: String(localized: "No Matching Awards")
        ),
        context: context,
        state: listState!
    )

    var layout: DexModuleLayout {
        .singlePane(content: listViewController, extendsUnderTitlebar: true)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}

private enum AwardColumns {
    static var columns: [TableColumnSpec<Award>] {
        [
            .identifier("Number", \.id),
            .text("Name", title: String(localized: "Award", table: "Dex"), width: 200, isHideable: false, \.name),
            .text("Description", title: String(localized: "Description", table: "Dex"), width: 340, \.description),
            .text("HowToObtain", title: String(localized: "HowToObtain", table: "Dex"), width: 360, \.howToObtain),
        ]
    }
}
