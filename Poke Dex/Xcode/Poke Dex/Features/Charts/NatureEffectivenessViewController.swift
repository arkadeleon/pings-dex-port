//
//  NatureEffectivenessViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane sortable 25-Nature reference chart (`DB_NO_NT` + `ID_NT_Name`) showing
/// increased/decreased stats (`+10%` / `−10%`), liked/disliked Berry flavors, and per-stat modifiers.
@MainActor
final class NatureEffectivenessViewController: NSViewController {
    private static let increasedStyle = TableCellStyle(
        background: DexColor(224, 245, 230),
        textColor: DexColor(22, 118, 56),
        isBold: true
    )
    private static let decreasedStyle = TableCellStyle(
        background: DexColor(252, 232, 232),
        textColor: DexColor(178, 42, 42),
        isBold: true
    )

    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let listState: ListState
    private let table: ListTable<Nature>

    private var languageTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    init(database: Result<Database, DatabaseError> = PokeDatabase.shared, listState: ListState, settings: DexSettings? = nil) {
        self.database = database
        self.settings = settings ?? .shared
        self.listState = listState
        self.table = ListTable<Nature>(
            autosaveName: "NatureList",
            columns: Self.makeColumns(),
            id: \.id,
            fitsRows: false
        )
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        languageTask?.cancel()
        searchTask?.cancel()
        loadTask?.cancel()
    }

    override func loadView() {
        let root = NSView()
        view = root

        table.scrollView.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(table.scrollView)
        NSLayoutConstraint.activate([
            table.scrollView.topAnchor.constraint(equalTo: root.topAnchor),
            table.scrollView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            table.scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            table.scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        table.isIncluded = { [weak self] nature in
            self?.matchesSearch(nature) ?? true
        }

        loadData(language: settings.gameLanguage)

        languageTask = observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
            self?.loadData(language: language)
        }

        searchTask = observeChanges({ [listState] in listState.searchText }) { [weak self] _ in
            self?.applyFilter()
        }
    }

    private func loadData(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                let natures = try await Nature.all(in: db, language: language)
                guard !Task.isCancelled else { return }
                self.table.setRows(natures)
                self.updateCounts()
            } catch {
                // Keep previous rows if reload fails.
            }
        }
    }

    private func applyFilter() {
        table.isIncluded = { [weak self] nature in
            self?.matchesSearch(nature) ?? true
        }
        updateCounts()
    }

    private func updateCounts() {
        listState.totalCount = table.sourceRows.count
        listState.shownCount = table.rows.count
    }

    private func matchesSearch(_ nature: Nature) -> Bool {
        let query = listState.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        if listState.matchesSearch(nature.name) { return true }
        if let inc = nature.increasedStat, listState.matchesSearch(inc.title) { return true }
        if let dec = nature.decreasedStat, listState.matchesSearch(dec.title) { return true }
        if let liked = nature.likedFlavor, listState.matchesSearch(liked.title) { return true }
        if let disliked = nature.dislikedFlavor, listState.matchesSearch(disliked.title) { return true }
        if nature.isNeutral && listState.matchesSearch(String(localized: "Neutral")) { return true }
        return false
    }

    // MARK: - Columns

    private static func makeColumns() -> [TableColumnSpec<Nature>] {
        var columns: [TableColumnSpec<Nature>] = [
            .identifier("id", width: 44, \.id),
            .text("name", title: String(localized: "Name", table: "Dex"), width: 130, isHideable: false, \.name),
            TableColumnSpec(
                id: "increased",
                title: String(localized: "Increased (+10%)"),
                width: 120,
                minWidth: 80,
                cell: { nature in
                    .text(nature.increasedStat?.title ?? "–")
                },
                areInIncreasingOrder: { lhs, rhs in
                    (lhs.increasedStat?.rawValue ?? Int.max) < (rhs.increasedStat?.rawValue ?? Int.max)
                },
                style: { nature in
                    nature.increasedStat == nil ? nil : increasedStyle
                }
            ),
            TableColumnSpec(
                id: "decreased",
                title: String(localized: "Decreased (−10%)"),
                width: 120,
                minWidth: 80,
                cell: { nature in
                    .text(nature.decreasedStat?.title ?? "–")
                },
                areInIncreasingOrder: { lhs, rhs in
                    (lhs.decreasedStat?.rawValue ?? Int.max) < (rhs.decreasedStat?.rawValue ?? Int.max)
                },
                style: { nature in
                    nature.decreasedStat == nil ? nil : decreasedStyle
                }
            ),
            TableColumnSpec(
                id: "likedFlavor",
                title: String(localized: "Likes"),
                width: 96,
                minWidth: 70,
                cell: { nature in
                    .text(nature.likedFlavor?.title ?? "–")
                },
                areInIncreasingOrder: { lhs, rhs in
                    (lhs.likedFlavor?.rawValue ?? Int.max) < (rhs.likedFlavor?.rawValue ?? Int.max)
                },
                style: { nature in
                    guard let flavor = nature.likedFlavor else { return nil }
                    return TableCellStyle(background: flavor.badgeColor, textColor: .white, isBold: true)
                }
            ),
            TableColumnSpec(
                id: "dislikedFlavor",
                title: String(localized: "Dislikes"),
                width: 96,
                minWidth: 70,
                cell: { nature in
                    .text(nature.dislikedFlavor?.title ?? "–")
                },
                areInIncreasingOrder: { lhs, rhs in
                    (lhs.dislikedFlavor?.rawValue ?? Int.max) < (rhs.dislikedFlavor?.rawValue ?? Int.max)
                }
            ),
        ]

        for stat in Nature.modifiableStats {
            columns.append(makeStatModifierColumn(stat: stat))
        }

        return columns
    }

    private static func makeStatModifierColumn(stat: PokeStat) -> TableColumnSpec<Nature> {
        let id: String = switch stat {
        case .hp: "hp"
        case .attack: "atk"
        case .defense: "def"
        case .spAttack: "spAtk"
        case .spDefense: "spDef"
        case .speed: "spd"
        }

        return TableColumnSpec(
            id: id,
            title: stat.title,
            width: 68,
            minWidth: 52,
            alignment: .right,
            isMonospacedDigits: true,
            cell: { nature in
                let mod = nature.modifier(for: stat)
                if mod > 0.01 { return .text("+10%") }
                if mod < -0.01 { return .text("−10%") }
                return .text("–")
            },
            areInIncreasingOrder: { lhs, rhs in
                lhs.modifier(for: stat) < rhs.modifier(for: stat)
            },
            style: { nature in
                let mod = nature.modifier(for: stat)
                if mod > 0.01 { return increasedStyle }
                if mod < -0.01 { return decreasedStyle }
                return nil
            }
        )
    }
}
