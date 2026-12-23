//
//  LocationDetailViewController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The selected location: its area map and name, gathering points filtered by rank, area,
/// gathering type, and item name, plus quests and Veggie Elder trades at the location.
final class LocationDetailViewController: NSViewController, NSSearchFieldDelegate {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let mapView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")

    private let rankControl = NSSegmentedControl()
    private let areaButton = NSPopUpButton()
    private let typeButton = NSPopUpButton()
    private let itemFilterField = NSSearchField()
    private let selectionGroup = DetailSelectionGroup()
    private var gatheringSection: DetailSectionView!
    private var gatheringTable: DetailTable!
    private var questsSection: DetailSectionView!
    private var questsTable: DetailTable!
    private var veggieElderSection: DetailSectionView!
    private var veggieElderTable: DetailTable!

    private var items: [GatheringItem] = []
    private var rank = GatheringRank.low
    private var areaID: Int?
    private var typeID: Int?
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
        gatheringSection = makeGatheringSection()
        stackView.addArrangedSubview(gatheringSection)

        let questsTitle = String(localized: "Quest", table: "Dex")
        questsTable = DetailTable(
            title: questsTitle,
            autosaveName: "LocationDetail.quests",
            columns: LocationQueries.questColumns,
            navigator: navigator,
            selectionGroup: selectionGroup
        )
        questsSection = DetailSectionView(title: questsTitle, content: questsTable.view)
        stackView.addArrangedSubview(questsSection)

        let veggieElderTitle = String(localized: "VeggieElder", table: "Dex")
        veggieElderTable = DetailTable(
            title: veggieElderTitle,
            autosaveName: "LocationDetail.veggieElder",
            columns: LocationQueries.veggieElderColumns,
            navigator: navigator,
            selectionGroup: selectionGroup
        )
        veggieElderSection = DetailSectionView(title: veggieElderTitle, content: veggieElderTable.view)
        stackView.addArrangedSubview(veggieElderSection)
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        mapView.setAccessibilityLabel(String(localized: "Map"))

        let header = NSStackView(views: [mapView, nameField])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 12
        NSLayoutConstraint.activate([
            mapView.widthAnchor.constraint(equalToConstant: 128),
            mapView.heightAnchor.constraint(equalToConstant: 128),
        ])
        return header
    }

    private func makeGatheringSection() -> DetailSectionView {
        let title = String(localized: "Gathering")
        gatheringTable = DetailTable(
            title: title,
            autosaveName: "LocationDetail.gathering",
            columns: GatheringTable.columns,
            navigator: navigator,
            selectionGroup: selectionGroup
        )

        rankControl.segmentCount = GatheringRank.allCases.count
        for (index, rank) in GatheringRank.allCases.enumerated() {
            rankControl.setLabel(rank.title, forSegment: index)
        }
        rankControl.trackingMode = .selectOne
        rankControl.selectedSegment = 0
        rankControl.target = self
        rankControl.action = #selector(rankChanged(_:))
        rankControl.setAccessibilityLabel(String(localized: "Rank"))

        for (button, label) in [(areaButton, String(localized: "Area", table: "Dex")), (typeButton, String(localized: "TypeLabel", table: "Dex"))] {
            button.target = self
            button.action = #selector(filterChanged(_:))
            button.setAccessibilityLabel(label)
        }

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

        let filters = NSStackView(views: [
            rankControl,
            NSTextField(labelWithString: String(localized: "Area", table: "Dex") + ":"), areaButton,
            NSTextField(labelWithString: String(localized: "TypeLabel", table: "Dex") + ":"), typeButton,
            spacer,
            itemFilterField,
        ])
        filters.alignment = .centerY
        filters.spacing = 8
        filters.setCustomSpacing(16, after: rankControl)
        filters.setCustomSpacing(16, after: areaButton)

        let stack = NSStackView(views: [filters, gatheringTable.view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        filters.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        gatheringTable.view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        return DetailSectionView(title: title, content: stack)
    }

    private func setOptions(_ options: [FilterGroup.Option], of button: NSPopUpButton, selection: Int?) {
        button.removeAllItems()
        button.addItem(withTitle: String(localized: "All"))
        button.lastItem?.tag = Int.min
        button.menu?.addItem(.separator())
        for option in options {
            button.addItem(withTitle: option.title)
            button.lastItem?.tag = option.value
            button.lastItem?.image = option.iconName.flatMap(NSImage.pixelArt(named:))
        }
        button.selectItem(withTag: selection ?? Int.min)
    }

    @objc private func rankChanged(_ sender: NSSegmentedControl) {
        rank = GatheringRank.allCases[sender.selectedSegment]
        showItems(keepsSelection: false)
    }

    @objc private func filterChanged(_ sender: NSPopUpButton) {
        let tag = sender.selectedTag()
        let value = tag == Int.min ? nil : tag
        if sender === areaButton {
            areaID = value
        } else {
            typeID = value
        }
        showItems(keepsSelection: false)
    }

    func controlTextDidChange(_ notification: Notification) {
        guard notification.object as? NSSearchField === itemFilterField else { return }
        itemSearchText = itemFilterField.stringValue
        showItems(keepsSelection: false)
    }

    /// `⌥⌘F` focuses the inline gathering item filter field.
    func focusItemFilter() {
        guard !stackView.isHidden else { return }
        view.window?.makeFirstResponder(itemFilterField)
    }

    private func showItems(keepsSelection: Bool, adjustsRankForItemFilter: Bool = false) {
        let ranks = Set(items.map(\.rank))
        for (index, rank) in GatheringRank.allCases.enumerated() {
            rankControl.setEnabled(ranks.contains(rank.rawValue), forSegment: index)
        }
        var shownRank = ranks.contains(rank.rawValue) ? rank : GatheringRank.allCases.first { ranks.contains($0.rawValue) } ?? rank
        var rows = GatheringTable.rows(of: items, rank: shownRank, areaID: areaID, typeID: typeID, searchText: itemSearchText)
        if adjustsRankForItemFilter, rows.isEmpty, !itemSearchText.isEmpty {
            for candidate in GatheringRank.allCases where ranks.contains(candidate.rawValue) {
                let candidateRows = GatheringTable.rows(of: items, rank: candidate, areaID: areaID, typeID: typeID, searchText: itemSearchText)
                if !candidateRows.isEmpty {
                    shownRank = candidate
                    rank = candidate
                    rows = candidateRows
                    break
                }
            }
        }
        rankControl.selectedSegment = GatheringRank.allCases.firstIndex(of: shownRank) ?? 0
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
        questsSection.isHidden = hidesEmptySections && questsTable.isEmpty
        veggieElderSection.isHidden = hidesEmptySections && veggieElderTable.isEmpty
    }

    // MARK: Loading

    private func load(_ request: LocationDetailRequest) {
        guard request != shownRequest else { return }
        let isLinkNavigation = shownRequest.map { request.linkNavigationCount != $0.linkNavigationCount }
            ?? (request.destination.itemFilter != nil)
        if isLinkNavigation {
            areaID = nil
            typeID = nil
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
                if let location = try await LocationQueries.find(locationID, in: database, language: request.language) {
                    let items = try await LocationQueries.gatheringItems(at: locationID, in: database, language: request.language)
                    let options = try await LocationQueries.gatheringFilterOptions(in: database, language: request.language)
                    let quests = try await LocationQueries.quests(at: locationID, in: database, language: request.language)
                    let veggieElder = try await LocationQueries.veggieElderTrades(at: locationID, in: database, language: request.language)
                    content = LocationDetailContent(
                        location: location,
                        items: items,
                        options: options,
                        quests: quests,
                        veggieElder: veggieElder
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
        let mapImage = NSImage(named: content.location.mapName)
        mapView.image = mapImage
        mapView.isHidden = mapImage == nil
        nameField.stringValue = content.location.name
        setOptions(content.options.areas, of: areaButton, selection: areaID)
        setOptions(content.options.types, of: typeButton, selection: typeID)
        items = content.items
        showItems(keepsSelection: keepsScrollPosition, adjustsRankForItemFilter: adjustsRankForItemFilter)
        questsTable.setRows(content.quests, keepsSelection: keepsScrollPosition)
        veggieElderTable.setRows(content.veggieElder, keepsSelection: keepsScrollPosition)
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
    let items: [GatheringItem]
    let options: GatheringFilterOptions
    let quests: [DetailRow]
    let veggieElder: [DetailRow]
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
