//
//  LocationDetailViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit

/// The selected location, as form `z`: its area map and name, then what can be gathered there,
/// one rank at a time, filtered by area and gathering type.
final class LocationDetailViewController: NSViewController {
    private let navigator: Navigator
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let mapView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")

    /// Picks the rank, in place of the exe's three side-by-side rank grids.
    private let rankControl = NSSegmentedControl()
    /// The exe's area and type combos, each with "All" in place of its checkbox.
    private let areaButton = NSPopUpButton()
    private let typeButton = NSPopUpButton()
    private var table: DetailTable!

    private var items: [GatheringItem] = []
    /// The rank, area and type chosen, kept while browsing locations as the exe keeps its
    /// grids' filters when another radio is picked.
    private var rank = GatheringRank.low
    private var areaID: Int?
    private var typeID: Int?

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: LocationDetailRequest?

    init(navigator: Navigator, settings: AppSettings = .shared) {
        self.navigator = navigator
        self.settings = settings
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
        stackView.addArrangedSubview(makeGatheringSection())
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

    private func makeGatheringSection() -> NSView {
        let title = String(localized: "Gathering")
        table = DetailTable(title: title, autosaveName: "LocationDetail.gathering", columns: GatheringItem.columns, navigator: navigator)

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
        let filters = NSStackView(views: [
            rankControl,
            NSTextField(labelWithString: String(localized: "Area", table: "Dex") + ":"), areaButton,
            NSTextField(labelWithString: String(localized: "TypeLabel", table: "Dex") + ":"), typeButton,
        ])
        filters.spacing = 8
        filters.setCustomSpacing(16, after: rankControl)
        filters.setCustomSpacing(16, after: areaButton)

        let stack = NSStackView(views: [filters, table.view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        table.view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        return DetailSectionView(title: title, content: stack)
    }

    /// Fills a combo with "All" and `options`, keeping the choice when it's still there.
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

    /// The rank's items that pass the combos. A rank without items, such as Low rank at
    /// locations 9–15, can't be picked; another is shown instead.
    private func showItems(keepsSelection: Bool) {
        let ranks = Set(items.map(\.rank))
        for (index, rank) in GatheringRank.allCases.enumerated() {
            rankControl.setEnabled(ranks.contains(rank.rawValue), forSegment: index)
        }
        let shownRank = ranks.contains(rank.rawValue) ? rank : GatheringRank.allCases.first { ranks.contains($0.rawValue) } ?? rank
        rankControl.selectedSegment = GatheringRank.allCases.firstIndex(of: shownRank) ?? 0
        table.setRows(GatheringItem.rows(of: items, rank: shownRank, areaID: areaID, typeID: typeID), keepsSelection: keepsSelection)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                LocationDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                // Leaving the module keeps the location, so coming back doesn't reload it.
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

    // MARK: Loading

    private func load(_ request: LocationDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let locationID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                var content: LocationDetailContent?
                if let location = try await Location.find(locationID, in: database, language: request.language) {
                    content = LocationDetailContent(
                        location: location,
                        items: try await GatheringItem.all(at: locationID, in: database, language: request.language),
                        options: try await GatheringFilterOptions.load(in: database, language: request.language)
                    )
                }
                guard let self, !Task.isCancelled else { return }
                let isSameLocation = shownRequest?.destination.entryID == locationID
                shownRequest = request
                show(content, keepsScrollPosition: isSameLocation)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ content: LocationDetailContent?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Location")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        mapView.image = NSImage(named: content.location.mapName)
        nameField.stringValue = content.location.name
        setOptions(content.options.areas, of: areaButton, selection: areaID)
        setOptions(content.options.types, of: typeButton, selection: typeID)
        items = content.items
        showItems(keepsSelection: keepsScrollPosition)

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }
}

/// A loaded location.
private nonisolated struct LocationDetailContent: Sendable {
    let location: Location
    let items: [GatheringItem]
    let options: GatheringFilterOptions
}

/// What the location detail shows, compared to skip reloading when nothing changed.
private nonisolated struct LocationDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}
