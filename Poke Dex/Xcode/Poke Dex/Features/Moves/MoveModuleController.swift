//
//  MoveModuleController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// The Moves module in one window: sortable/filterable list of all 728 moves + detail pane.
@MainActor
final class MoveModuleController: DexModuleController {
    private static let typeCellIdentifier = NSUserInterfaceItemIdentifier("MoveTypeBadgeCell")

    private let filters = MoveFilters()
    let listState: ListState?
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = makeListViewController()

    private(set) lazy var detailViewController: NSViewController = MoveDetailViewController(
        navigator: context.navigator,
        settings: context.settings,
        database: context.database
    )

    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }

    init(context: DexWindowContext) {
        self.context = context
        self.listState = ListState(
            filterGroups: filters.allGroups,
            rangeFilters: filters.allRangeFilters
        )
    }

    private func makeListViewController() -> NSViewController {
        EntryListViewController(
            .init(
                module: .move,
                table: ListTable<Move>(
                    autosaveName: "MoveList",
                    columns: [
                        .identifier("MoveID", title: "#", width: 44, \.id),
                        .text(
                            "Name",
                            title: String(localized: "Move", table: "Dex"),
                            width: 170,
                            isHideable: false,
                            \.name
                        ),
                        TableColumnSpec<Move>(
                            id: "Type",
                            title: String(localized: "TypeLabel", table: "Dex"),
                            width: 68,
                            minWidth: 62,
                            cell: { move in
                                .custom(text: move.typeName) { tableView in
                                    let view = (tableView.makeView(withIdentifier: Self.typeCellIdentifier, owner: nil) as? TypeBadgePairView)
                                        ?? {
                                            let created = TypeBadgePairView()
                                            created.identifier = Self.typeCellIdentifier
                                            return created
                                        }()
                                    view.configure(primary: move.type, secondary: nil, names: [move.type: move.typeName])
                                    return view
                                }
                            },
                            areInIncreasingOrder: { $0.type.rawValue < $1.type.rawValue }
                        ),
                        TableColumnSpec<Move>(
                            id: "Category",
                            title: String(localized: "Category", table: "Dex"),
                            width: 80,
                            minWidth: 60,
                            cell: { .icon($0.category.iconName, text: $0.categoryName) },
                            areInIncreasingOrder: { $0.category.rawValue < $1.category.rawValue }
                        ),
                        TableColumnSpec<Move>(
                            id: "Power",
                            title: String(localized: "Power", table: "Dex"),
                            width: 48,
                            minWidth: 38,
                            alignment: .right,
                            isMonospacedDigits: true,
                            cell: { .text($0.power > 0 ? "\($0.power)" : "–") },
                            areInIncreasingOrder: { $0.power < $1.power }
                        ),
                        TableColumnSpec<Move>(
                            id: "Accuracy",
                            title: String(localized: "Accuracy", table: "Dex"),
                            width: 52,
                            minWidth: 42,
                            alignment: .right,
                            isMonospacedDigits: true,
                            cell: { .text($0.accuracy > 0 ? "\($0.accuracy)%" : "–") },
                            areInIncreasingOrder: { $0.accuracy < $1.accuracy }
                        ),
                        .number("PP", title: String(localized: "PP", table: "Dex"), width: 40, \.pp),
                        TableColumnSpec<Move>(
                            id: "Priority",
                            title: String(localized: "Priority", table: "Dex"),
                            width: 52,
                            minWidth: 40,
                            alignment: .right,
                            isMonospacedDigits: true,
                            cell: { .text(NumberText.signedOrDash($0.priority)) },
                            areInIncreasingOrder: { $0.priority < $1.priority }
                        ),
                        TableColumnSpec<Move>(
                            id: "Generation",
                            title: String(localized: "Generation", table: "Dex"),
                            width: 62,
                            minWidth: 46,
                            cell: { .text($0.generationTitle) },
                            areInIncreasingOrder: { $0.generation < $1.generation }
                        ),
                        TableColumnSpec<Move>(
                            id: "Range",
                            title: String(localized: "Range", table: "Dex"),
                            width: 64,
                            minWidth: 48,
                            isHiddenByDefault: true,
                            cell: { .icon($0.rangeIconName, text: "#\($0.rangeID)") },
                            areInIncreasingOrder: { $0.rangeID < $1.rangeID }
                        ),
                        TableColumnSpec<Move>(
                            id: "TMHM",
                            title: String(localized: "TMHM", table: "Dex"),
                            width: 96,
                            minWidth: 64,
                            isHiddenByDefault: true,
                            cell: { .text($0.tmhmSummary) },
                            areInIncreasingOrder: { $0.tmhmSummary.localizedStandardCompare($1.tmhmSummary) == .orderedAscending }
                        ),
                    ],
                    id: \.id
                ),
                load: { [filters] database, language throws(DatabaseError) in
                    let list = try await Move.all(in: database, language: language)
                    await MainActor.run {
                        filters.updateOptions(from: list)
                    }
                    return list
                },
                matches: { [filters] move, state in
                    filters.matches(move, state: state)
                },
                loadErrorTitle: String(localized: "Can’t Load Moves"),
                noMatchesTitle: String(localized: "No Matching Moves")
            ),
            context: context,
            state: listState!
        )
    }
}
