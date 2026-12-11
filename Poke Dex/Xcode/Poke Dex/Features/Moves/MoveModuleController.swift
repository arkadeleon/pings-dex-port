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
final class MoveModuleController: NSObject, DexModuleController {
    private static let typeCellIdentifier = NSUserInterfaceItemIdentifier("MoveTypeBadgeCell")

    private let filters = MoveFilters()
    let listState: ListState?
    private let navigator: DexNavigator
    private var versionObservationTask: Task<Void, Never>?
    private weak var versionPopUp: NSPopUpButton?

    private(set) lazy var listViewController: NSViewController = makeListViewController()

    private(set) lazy var detailViewController: NSViewController = MoveDetailViewController(
        navigator: navigator
    )

    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }

    var toolbarAccessory: ToolbarAccessory? {
        makeVersionToolbarAccessory()
    }

    init(navigator: DexNavigator) {
        self.navigator = navigator
        self.listState = ListState(
            filterGroups: filters.allGroups,
            rangeFilters: filters.allRangeFilters
        )
        super.init()
    }

    deinit {
        versionObservationTask?.cancel()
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
            navigator: navigator,
            state: listState!,
            database: PokeDatabase.shared
        )
    }

    private func makeVersionToolbarAccessory() -> ToolbarAccessory {
        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        popUp.controlSize = .regular
        for version in GameVersion.allCases {
            popUp.addItem(withTitle: version.title)
            if let item = popUp.lastItem {
                item.tag = version.rawValue
                if let image = NSImage(named: version.iconName)?.copy() as? NSImage {
                    image.size = NSSize(width: 16, height: 16)
                    item.image = image
                }
            }
        }
        popUp.selectItem(withTag: PokeSettings.shared.gameVersion.rawValue)
        popUp.target = self
        popUp.action = #selector(gameVersionChanged(_:))
        popUp.widthAnchor.constraint(lessThanOrEqualToConstant: 210).isActive = true
        versionPopUp = popUp

        versionObservationTask?.cancel()
        versionObservationTask = observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
            self?.versionPopUp?.selectItem(withTag: version.rawValue)
        }

        let menu = NSMenu(title: String(localized: "Game Version"))
        for version in GameVersion.allCases {
            let item = NSMenuItem(title: version.title, action: #selector(gameVersionMenuSelected(_:)), keyEquivalent: "")
            item.target = self
            item.tag = version.rawValue
            menu.addItem(item)
        }

        return ToolbarAccessory(view: popUp, label: String(localized: "Game Version"), menu: menu)
    }

    @objc private func gameVersionChanged(_ sender: NSPopUpButton) {
        if let version = GameVersion(rawValue: sender.selectedTag()) {
            PokeSettings.shared.gameVersion = version
        }
    }

    @objc private func gameVersionMenuSelected(_ sender: NSMenuItem) {
        if let version = GameVersion(rawValue: sender.tag) {
            PokeSettings.shared.gameVersion = version
        }
    }
}
