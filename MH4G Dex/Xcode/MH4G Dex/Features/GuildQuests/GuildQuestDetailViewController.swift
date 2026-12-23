//
//  GuildQuestDetailViewController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The selected Guild Quest monster: header with link to Monsters, level tier picker (`Lv. 1–140`),
/// inline item filter, and the three reward tables (Base, Monster, Line 2).
final class GuildQuestDetailViewController: NSViewController, NSSearchFieldDelegate {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let monsterButton = NSButton(title: "", target: nil, action: nil)
    private let rankButton = NSPopUpButton()
    private let itemFilterField = NSSearchField()
    private let selectionGroup = DetailSelectionGroup()
    private var sections: [(type: GuildQuestRewardType, view: DetailSectionView, table: DetailTable)] = []

    private var currentMonsterID: Int?
    private var rewards: [GuildQuestReward] = []
    private var rank = GuildQuestRank.lv1To15
    private var itemSearchText = ""

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: GuildQuestDetailRequest?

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
        let view = GuildQuestDetailRootView()
        view.onFocusItemFilter = { [weak self] in
            self?.focusItemFilter()
        }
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
        stackView.addArrangedSubview(makeFilterBar())
        for rewardType in GuildQuestRewardType.allCases {
            let table = DetailTable(
                title: rewardType.title,
                autosaveName: rewardType.autosaveName,
                columns: GuildQuestQueries.rewardColumns,
                navigator: navigator,
                selectionGroup: selectionGroup
            )
            let sectionView = DetailSectionView(title: rewardType.title, content: table.view)
            stackView.addArrangedSubview(sectionView)
            sections.append((rewardType, sectionView, table))
        }
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        monsterButton.title = String(localized: "View Monster")
        monsterButton.bezelStyle = .rounded
        monsterButton.controlSize = .small
        monsterButton.target = self
        monsterButton.action = #selector(openMonster(_:))

        let titleStack = NSStackView(views: [nameField, monsterButton])
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 6

        let header = NSStackView(views: [iconView, titleStack])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 12
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 72),
            iconView.heightAnchor.constraint(equalToConstant: 72),
        ])
        return header
    }

    private func makeFilterBar() -> NSView {
        rankButton.target = self
        rankButton.action = #selector(rankChanged(_:))
        rankButton.setAccessibilityLabel(String(localized: "Level", table: "Dex"))

        itemFilterField.placeholderString = String(localized: "Filter Items…")
        itemFilterField.sendsSearchStringImmediately = true
        itemFilterField.delegate = self
        itemFilterField.setAccessibilityLabel(String(localized: "Filter Items"))
        itemFilterField.toolTip = String(localized: "Filter Guild Quest rewards (⌥⌘F)")
        if let cell = itemFilterField.cell as? NSSearchFieldCell {
            cell.searchButtonCell?.image = NSImage(
                systemSymbolName: "line.3.horizontal.decrease",
                accessibilityDescription: String(localized: "Filter Items")
            )
            cell.searchButtonCell?.alternateImage = cell.searchButtonCell?.image
        }
        itemFilterField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        itemFilterField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let preferredWidth = itemFilterField.widthAnchor.constraint(equalToConstant: 200)
        preferredWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            itemFilterField.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            preferredWidth,
        ])

        let spacer = NSView()
        spacer.setContentHuggingPriority(.fittingSizeCompression, for: .horizontal)

        let bar = NSStackView(views: [
            NSTextField(labelWithString: String(localized: "Level", table: "Dex") + ":"),
            rankButton,
            spacer,
            itemFilterField,
        ])
        bar.alignment = .centerY
        bar.spacing = 8
        return bar
    }

    @objc private func openMonster(_ sender: NSButton) {
        guard let currentMonsterID else { return }
        navigator.go(to: Destination(module: .monster, entryID: currentMonsterID))
    }

    @objc private func rankChanged(_ sender: NSPopUpButton) {
        if let selected = GuildQuestRank(rawValue: sender.selectedTag()) {
            rank = selected
            showRewards(keepsSelection: false)
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        guard notification.object as? NSSearchField === itemFilterField else { return }
        itemSearchText = itemFilterField.stringValue
        showRewards(keepsSelection: false)
    }

    func focusItemFilter() {
        guard !stackView.isHidden else { return }
        view.window?.makeFirstResponder(itemFilterField)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                GuildQuestDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                guard request.destination.module == .guildQuest else { return }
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

    private func load(_ request: GuildQuestDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let monsterID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                var content: GuildQuestDetailContent?
                if let monster = try await GuildQuestQueries.findMonster(monsterID, in: database, language: request.language) {
                    let rewards = try await GuildQuestQueries.rewards(for: monsterID, in: database, language: request.language)
                    content = GuildQuestDetailContent(monster: monster, rewards: rewards)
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

    private func show(_ content: GuildQuestDetailContent?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Guild Quest")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        currentMonsterID = content.monster.id
        iconView.image = NSImage(named: content.monster.largeIconName)
        nameField.stringValue = content.monster.name
        rewards = content.rewards

        let availableRanks = Set(rewards.map(\.rank))
        let orderedRanks = GuildQuestRank.allCases.filter { availableRanks.contains($0.rawValue) }
        rankButton.removeAllItems()
        for tier in orderedRanks {
            rankButton.addItem(withTitle: tier.title)
            rankButton.lastItem?.tag = tier.rawValue
        }
        if !availableRanks.contains(rank.rawValue), let first = orderedRanks.first {
            rank = first
        }
        rankButton.selectItem(withTag: rank.rawValue)

        showRewards(keepsSelection: keepsScrollPosition)
        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    private func showRewards(keepsSelection: Bool) {
        for (rewardType, _, table) in sections {
            let rows = GuildQuestQueries.rows(of: rewards, rank: rank, type: rewardType, searchText: itemSearchText)
            table.setRows(rows, keepsSelection: keepsSelection)
        }
        view.needsLayout = true
    }
}

private struct GuildQuestDetailContent: Sendable {
    let monster: GuildQuestMonster
    let rewards: [GuildQuestReward]
}

private struct GuildQuestDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}

/// Root view that intercepts `⌥⌘F` to focus the inline Guild Quest reward filter.
private final class GuildQuestDetailRootView: NSView {
    var onFocusItemFilter: (() -> Void)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == [.command, .option],
           event.charactersIgnoringModifiers?.lowercased() == "f" {
            onFocusItemFilter?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
