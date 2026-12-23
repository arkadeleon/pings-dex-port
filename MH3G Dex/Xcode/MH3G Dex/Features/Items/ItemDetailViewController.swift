//
//  ItemDetailViewController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import MHDexKit

/// The selected item: a header with its icon, name, and rarity, its stats, then a table for
/// each way to get it and each use.
final class ItemDetailViewController: NSViewController {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let rarityBadge = BadgeView()
    private let statsView = StatsGridView()
    private var sections: [(section: ItemDetailSection, view: DetailSectionView, table: DetailTable)] = []
    private let selectionGroup = DetailSelectionGroup()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    /// The item and language the pane shows, once loaded.
    private var shownRequest: ItemDetailRequest?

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
        stackView.addArrangedSubview(statsView)
        for section in ItemDetailSection.allCases {
            let table = DetailTable(
                title: section.title,
                autosaveName: section.autosaveName,
                columns: section.columns,
                navigator: navigator,
                selectionGroup: selectionGroup
            )
            let sectionView = DetailSectionView(title: section.title, content: table.view)
            stackView.addArrangedSubview(sectionView)
            sections.append((section, sectionView, table))
        }
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let titleStack = NSStackView(views: [nameField, rarityBadge])
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 4

        let header = NSStackView(views: [iconView, titleStack])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 10
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 32),
            iconView.heightAnchor.constraint(equalToConstant: 32),
        ])
        return header
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                ItemDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                guard request.destination.module == .item else { return }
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
        let hidesEmptySections = settings.hidesEmptySections
        for (_, view, table) in sections {
            view.isHidden = hidesEmptySections && table.isEmpty
        }
    }

    // MARK: Loading

    private func load(_ request: ItemDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let itemID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let sections = sections.map(\.section)
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let item = try await ItemQueries.find(itemID, in: database, language: request.language)
                var rows: [ItemDetailSection : [DetailRow]] = [:]
                if let item {
                    for section in sections {
                        rows[section] = try await section.rows(
                            itemID: itemID,
                            itemName: item.name,
                            in: database,
                            language: request.language
                        )
                    }
                }
                guard let self, !Task.isCancelled else { return }
                let isSameItem = shownRequest?.destination.entryID == itemID
                shownRequest = request
                show(item.map { ($0, rows) }, keepsScrollPosition: isSameItem)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(
        _ content: (item: Item, rows: [ItemDetailSection : [DetailRow]])?,
        keepsScrollPosition: Bool = false,
        error: (any Error)? = nil
    ) {
        guard let (item, rows) = content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Item")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        iconView.image = NSImage(named: item.iconName)
        nameField.stringValue = item.name
        rarityBadge.text = BadgeView.rarity(item.rarity)
        statsView.setRows([
            (String(localized: "Carry"), item.carryText),
            (String(localized: "SellPx", table: "Dex"), NumberText.dashForZero(item.sellPrice)),
            (String(localized: "BuyPx", table: "Dex"), NumberText.dashForZero(item.buyPrice)),
        ])
        for (section, _, table) in sections {
            table.setRows(rows[section] ?? [], keepsSelection: keepsScrollPosition)
        }
        view.needsLayout = true

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }
}

/// What the item detail shows, compared to skip reloading when nothing changed.
private struct ItemDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}
