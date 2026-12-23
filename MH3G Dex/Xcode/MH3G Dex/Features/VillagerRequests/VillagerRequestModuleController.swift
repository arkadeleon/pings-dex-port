//
//  VillagerRequestModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Villager Requests module in one window.
final class VillagerRequestModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .villagerRequest,
            table: ListTable<VillagerRequest>(
                autosaveName: "VillagerRequestList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Request", table: "Dex"), width: 180, isHideable: false, \.name),
                    .number("ResourcePoint", title: String(localized: "ResourcePoint", table: "Dex"), width: 64, \.resourcePoints),
                    .text("Reward", title: String(localized: "Reward", table: "Dex"), width: 320, \.reward),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await VillagerRequestQueries.all(in: database, language: language)
            },
            matches: { request, state in request.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Villager Requests"),
            noMatchesTitle: String(localized: "No Matching Requests")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .villagerRequest,
        sections: VillagerRequestQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Request")
    ) { database, language, id throws(DatabaseError) in
        try await VillagerRequestQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
