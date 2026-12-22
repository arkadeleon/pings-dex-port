//
//  LocationDetailViewController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The selected location: its name and area map(s), ranked gathering items with inline filtering,
/// and quests held at this location.
final class LocationDetailViewController: NSViewController, NSSearchFieldDelegate {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let nameField = NSTextField(labelWithString: "")
    private let primaryMapView = PixelImageView()
    private let secondaryMapView = PixelImageView()
    private let selectionGroup = DetailSelectionGroup()

    private let rankControl = NSSegmentedControl()
    private let itemFilterField = NSSearchField()
    private var gatheringSection: DetailSectionView!
    private var gatheringTable: DetailTable!
    private var questSection: DetailSectionView!
    private var questTable: DetailTable!

    private var ranks: [GatheringRank] = []
    private var items: [GatheringItem] = []
    private var chosenRankID = 1
    private var itemSearchText = ""

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: LocationDetailRequest?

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
        let view = LocationDetailRootView()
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
        stackView.addArrangedSubview(makeGatheringSection())
        stackView.addArrangedSubview(makeQuestSection())
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        primaryMapView.setAccessibilityLabel(String(localized: "Map"))
        secondaryMapView.setAccessibilityLabel(String(localized: "Sub-Level Map"))
        for mapView in [primaryMapView, secondaryMapView] {
            NSLayoutConstraint.activate([
                mapView.widthAnchor.constraint(equalToConstant: 200),
                mapView.heightAnchor.constraint(equalToConstant: 200),
            ])
        }

        let maps = NSStackView(views: [primaryMapView, secondaryMapView])
        maps.orientation = .horizontal
        maps.alignment = .centerY
        maps.spacing = 12

        let header = NSStackView(views: [nameField, maps])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 10
        return header
    }

    private func makeGatheringSection() -> NSView {
        let title = String(localized: "Gathering")
        gatheringTable = DetailTable(
            title: title,
            autosaveName: "LocationDetail.gathering",
            columns: GatheringQuery.columns,
            navigator: navigator,
            selectionGroup: selectionGroup
        )

        rankControl.trackingMode = .selectOne
        rankControl.target = self
        rankControl.action = #selector(rankChanged(_:))
        rankControl.setAccessibilityLabel(String(localized: "Rank"))

        itemFilterField.placeholderString = String(localized: "Filter Items…")
        itemFilterField.sendsSearchStringImmediately = true
        itemFilterField.delegate = self
        itemFilterField.setAccessibilityLabel(String(localized: "Filter Items"))
        itemFilterField.toolTip = String(localized: "Filter gathering items in this location (⌥⌘F)")
        if let cell = itemFilterField.cell as? NSSearchFieldCell {
            cell.searchButtonCell?.image = NSImage(
                systemSymbolName: "line.3.horizontal.decrease",
                accessibilityDescription: String(localized: "Filter Items")
            )
            cell.searchButtonCell?.alternateImage = cell.searchButtonCell?.image
        }
        itemFilterField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        itemFilterField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let preferredWidth = itemFilterField.widthAnchor.constraint(equalToConstant: 180)
        preferredWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            itemFilterField.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            preferredWidth,
        ])

        let spacer = NSView()
        spacer.setContentHuggingPriority(.fittingSizeCompression, for: .horizontal)

        let controls = NSStackView(views: [rankControl, spacer, itemFilterField])
        controls.alignment = .centerY
        controls.spacing = 8

        let stack = NSStackView(views: [controls, gatheringTable.view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        controls.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        gatheringTable.view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        gatheringSection = DetailSectionView(title: title, content: stack)
        return gatheringSection
    }

    private func makeQuestSection() -> NSView {
        let title = String(localized: "Quest", table: "Dex")
        questTable = DetailTable(
            title: title,
            autosaveName: "LocationDetail.quests",
            columns: GatheringQuery.questColumns,
            navigator: navigator,
            selectionGroup: selectionGroup
        )
        questSection = DetailSectionView(title: title, content: questTable.view)
        return questSection
    }

    @objc private func rankChanged(_ sender: NSSegmentedControl) {
        guard ranks.indices.contains(sender.selectedSegment) else { return }
        chosenRankID = ranks[sender.selectedSegment].id
        showItems(keepsSelection: false)
    }

    func controlTextDidChange(_ notification: Notification) {
        guard notification.object as? NSSearchField === itemFilterField else { return }
        itemSearchText = itemFilterField.stringValue
        showItems(keepsSelection: false)
    }

    /// `⌥⌘F` focuses the inline gathering item filter field.
    func focusItemFilter() {
        guard !stackView.isHidden, !gatheringSection.isHidden else { return }
        view.window?.makeFirstResponder(itemFilterField)
    }

    private func showItems(keepsSelection: Bool, adjustsRankForItemFilter: Bool = false) {
        let availableRanks = Set(items.map(\.rankID))
        rankControl.segmentCount = ranks.count
        for (index, rank) in ranks.enumerated() {
            rankControl.setLabel(rank.name, forSegment: index)
            rankControl.setWidth(0, forSegment: index)
            rankControl.setEnabled(availableRanks.contains(rank.id), forSegment: index)
        }

        var shownRankID = availableRanks.contains(chosenRankID)
            ? chosenRankID
            : ranks.first { availableRanks.contains($0.id) }?.id ?? chosenRankID
        var rows = GatheringQuery.rows(of: items, rankID: shownRankID, searchText: itemSearchText)

        if adjustsRankForItemFilter, rows.isEmpty, !itemSearchText.isEmpty {
            for candidate in ranks where availableRanks.contains(candidate.id) {
                let candidateRows = GatheringQuery.rows(of: items, rankID: candidate.id, searchText: itemSearchText)
                if !candidateRows.isEmpty {
                    shownRankID = candidate.id
                    chosenRankID = candidate.id
                    rows = candidateRows
                    break
                }
            }
        }

        if let index = ranks.firstIndex(where: { $0.id == shownRankID }) {
            rankControl.selectedSegment = index
        }
        gatheringTable.setRows(rows, keepsSelection: keepsSelection)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                LocationDetailRequest(
                    destination: navigator.destination,
                    language: settings.gameLanguage,
                    linkNavigationCount: navigator.linkNavigationCount(for: .location)
                )
            }) { [weak self] request in
                guard request.destination.module == .location else { return }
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
        gatheringSection.isHidden = hidesEmptySections && items.isEmpty
        questSection.isHidden = hidesEmptySections && questTable.isEmpty
    }

    // MARK: - Loading

    private func load(_ request: LocationDetailRequest) {
        guard request != shownRequest else { return }
        let isLinkNavigation = shownRequest.map { request.linkNavigationCount != $0.linkNavigationCount }
            ?? (request.destination.itemFilter != nil)
        if isLinkNavigation {
            itemSearchText = request.destination.itemFilter ?? ""
            itemFilterField.stringValue = itemSearchText
        }

        loadTask?.cancel()
        guard let locationID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }

        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                var content: LocationDetailContent?
                if let location = try await LocationQuery.find(locationID, in: database, language: request.language) {
                    content = LocationDetailContent(
                        location: location,
                        ranks: try await GatheringQuery.ranks(in: database, language: request.language),
                        items: try await GatheringQuery.items(at: locationID, in: database, language: request.language),
                        quests: try await GatheringQuery.questRows(at: locationID, in: database, language: request.language)
                    )
                }
                guard let self, !Task.isCancelled else { return }
                let isSameLocation = shownRequest?.destination.entryID == locationID
                shownRequest = request
                show(content, keepsScrollPosition: isSameLocation && !isLinkNavigation, adjustsRankForItemFilter: isLinkNavigation)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(
        _ content: LocationDetailContent?,
        keepsScrollPosition: Bool = false,
        adjustsRankForItemFilter: Bool = false,
        error: (any Error)? = nil
    ) {
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Location")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }

        nameField.stringValue = content.location.name
        primaryMapView.image = NSImage(named: content.location.primaryMapName)
        let secondaryMap = NSImage(named: content.location.secondaryMapName)
        secondaryMapView.image = secondaryMap
        secondaryMapView.isHidden = secondaryMap == nil

        ranks = content.ranks
        items = content.items
        showItems(keepsSelection: keepsScrollPosition, adjustsRankForItemFilter: adjustsRankForItemFilter)
        questTable.setRows(content.quests, keepsSelection: keepsScrollPosition)
        view.needsLayout = true

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }
}

private struct LocationDetailContent: Sendable {
    let location: Location
    let ranks: [GatheringRank]
    let items: [GatheringItem]
    let quests: [DetailRow]
}

private struct LocationDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
    let linkNavigationCount: Int
}

/// Root view that intercepts `⌥⌘F` to focus the inline gathering item filter.
private final class LocationDetailRootView: NSView {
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
