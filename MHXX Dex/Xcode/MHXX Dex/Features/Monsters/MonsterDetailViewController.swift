//
//  MonsterDetailViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit

/// The selected monster: a header with its icon and name, then its drops by rank, its hitzones
/// under the part map, its status tolerances and how traps work on it, as in form `w`.
final class MonsterDetailViewController: NSViewController {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let partMapView = NSImageView()
    /// The map's proportions and greatest width, which change with the map.
    private var partMapConstraints: [NSLayoutConstraint] = []
    private var sections: [(section: MonsterDetailSection, view: DetailSectionView, table: DetailTable)] = []
    private let selectionGroup = DetailSelectionGroup()

    /// Picks the rank of the drops shown, in place of the exe's twelve stacked rank grids.
    private let rankControl = NSSegmentedControl()
    private var dropSection: DetailSectionView!
    private var dropTable: DetailTable!
    private var dropRanks: [MonsterDropRank] = []
    /// The rank the user chose, kept while browsing monsters that have it.
    private var chosenRankID: Int?

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    /// The monster and language the pane shows, once loaded.
    private var shownRequest: MonsterDetailRequest?

    init(context: DexWindowContext) {
        self.navigator = context.navigator
        self.database = context.database
        self.settings = context.settings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let view = NSView()
        for subview in [stackView, emptyState] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
            NSLayoutConstraint.activate([
                subview.topAnchor.constraint(equalTo: view.topAnchor),
                subview.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                subview.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                subview.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
        }
        stackView.isHidden = true
        self.view = view

        stackView.addArrangedSubview(makeHeader())
        stackView.addArrangedSubview(makeDropSection())
        for section in MonsterDetailSection.allCases {
            let table = DetailTable(title: section.title, autosaveName: section.autosaveName, columns: section.columns, navigator: navigator, selectionGroup: selectionGroup, columnSpacing: section.columnSpacing)
            let content = section == .hitzone ? makeHitzoneContent(table: table.view) : table.view
            let sectionView = DetailSectionView(title: section.title, content: content)
            stackView.addArrangedSubview(sectionView)
            sections.append((section, sectionView, table))
        }
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let header = NSStackView(views: [iconView, nameField])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 12
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 72),
            iconView.heightAnchor.constraint(equalToConstant: 72),
        ])
        return header
    }

    /// The drops section: the rank control over the drop table. It comes first, as the exe's
    /// Item panel does.
    private func makeDropSection() -> NSView {
        let title = String(localized: "MonsterReward", table: "Dex")
        dropTable = DetailTable(title: title, autosaveName: "MonsterDetail.drops", columns: MonsterDropRank.columns, navigator: navigator, selectionGroup: selectionGroup)
        rankControl.trackingMode = .selectOne
        rankControl.target = self
        rankControl.action = #selector(rankChanged(_:))
        rankControl.setAccessibilityLabel(String(localized: "Rank"))

        let stack = NSStackView(views: [rankControl, dropTable.view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        dropTable.view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        dropSection = DetailSectionView(title: title, content: stack)
        return dropSection
    }

    @objc private func rankChanged(_ sender: NSSegmentedControl) {
        guard dropRanks.indices.contains(sender.selectedSegment) else { return }
        chosenRankID = dropRanks[sender.selectedSegment].id
        dropTable.setRows(dropRanks[sender.selectedSegment].rows)
    }

    /// Shows a monster's ranks, keeping the chosen rank when it has one, else its first.
    private func showDropRanks(_ ranks: [MonsterDropRank], keepsSelection: Bool) {
        dropRanks = ranks
        rankControl.segmentCount = ranks.count
        for (index, rank) in ranks.enumerated() {
            rankControl.setLabel(rank.name, forSegment: index)
            rankControl.setWidth(0, forSegment: index)
        }
        let index = ranks.firstIndex { $0.id == chosenRankID } ?? 0
        if ranks.indices.contains(index) {
            rankControl.selectedSegment = index
        }
        dropTable.setRows(ranks.indices.contains(index) ? ranks[index].rows : [], keepsSelection: keepsSelection)
    }

    /// The part map above the hitzone table, as in the exe's Weakness panel. The map's numbers
    /// are the table's # column.
    private func makeHitzoneContent(table: NSView) -> NSView {
        partMapView.imageScaling = .scaleProportionallyDown
        partMapView.imageAlignment = .alignTopLeft
        partMapView.setAccessibilityLabel(String(localized: "Part Map"))
        partMapView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        partMapView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

        let stack = NSStackView(views: [partMapView, table])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        // The map fills the section up to its own width. A constraint toward its natural width
        // would outrank the split view's holding priority and widen the pane instead.
        let fillsSection = partMapView.widthAnchor.constraint(equalTo: stack.widthAnchor)
        fillsSection.priority = .defaultHigh
        NSLayoutConstraint.activate([
            table.widthAnchor.constraint(equalTo: stack.widthAnchor),
            partMapView.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            fillsSection,
        ])
        return stack
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                MonsterDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                // Leaving the module keeps the monster, so coming back doesn't reload it.
                guard request.destination.module == .monster else { return }
                self?.load(request)
            },
        ]
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    override func viewWillLayout() {
        super.viewWillLayout()
        // Hide Empty Panels applies as soon as it's switched in Settings.
        let hidesEmptySections = settings.hidesEmptySections
        for (_, view, table) in sections {
            view.isHidden = hidesEmptySections && table.isEmpty
        }
        dropSection.isHidden = hidesEmptySections && dropRanks.isEmpty
    }

    // MARK: Loading

    private func load(_ request: MonsterDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let monsterID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let sections = sections.map(\.section)
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let monster = try await Monster.find(monsterID, in: database, language: request.language)
                var content: MonsterDetailContent?
                if let monster {
                    var rows: [MonsterDetailSection: [DetailRow]] = [:]
                    for section in sections {
                        rows[section] = try await section.rows(monsterID: monsterID, in: database, language: request.language)
                    }
                    let dropRanks = try await MonsterDropRank.all(monsterID: monsterID, in: database, language: request.language)
                    content = MonsterDetailContent(monster: monster, rows: rows, dropRanks: dropRanks)
                }
                guard let self, !Task.isCancelled else { return }
                let isSameMonster = shownRequest?.destination.entryID == monsterID
                shownRequest = request
                show(content, keepsScrollPosition: isSameMonster)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ content: MonsterDetailContent?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Monster")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        let monster = content.monster
        iconView.image = NSImage(named: monster.largeIconName)
        nameField.stringValue = monster.name
        showDropRanks(content.dropRanks, keepsSelection: keepsScrollPosition)
        showPartMap(NSImage(named: monster.partMapName))
        for (section, _, table) in sections {
            table.setRows(content.rows[section] ?? [], keepsSelection: keepsScrollPosition)
        }
        view.needsLayout = true

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    /// Shows the map at its own size or narrower, keeping its proportions; small monsters have
    /// none.
    private func showPartMap(_ image: NSImage?) {
        partMapView.image = image
        partMapView.isHidden = image == nil
        NSLayoutConstraint.deactivate(partMapConstraints)
        partMapConstraints = []
        guard let image, image.size.width > 0 else { return }
        partMapConstraints = [
            partMapView.heightAnchor.constraint(equalTo: partMapView.widthAnchor, multiplier: image.size.height / image.size.width),
            partMapView.widthAnchor.constraint(lessThanOrEqualToConstant: image.size.width),
        ]
        NSLayoutConstraint.activate(partMapConstraints)
    }
}

/// A loaded monster's tables.
private nonisolated struct MonsterDetailContent: Sendable {
    let monster: Monster
    let rows: [MonsterDetailSection: [DetailRow]]
    let dropRanks: [MonsterDropRank]
}

/// What the monster detail shows, compared to skip reloading when nothing changed.
private nonisolated struct MonsterDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}
