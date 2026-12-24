//
//  EntryDetailViewController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// What a detail pane shows for one entry: a header, stats, and each section's rows.
public struct EntryDetail: Sendable {
    public var iconName: String?
    public var title: String
    /// Small tags under the title, such as "Rare 5" or a Pokémon's type.
    public var badges: [String]
    public var stats: [(label: String, value: String)]
    /// Where a stat's value leads, by its index in `stats`, such as a quest's location.
    public var statLinks: [Int : DexDestination]
    /// Stats drawn as more than text, by index in `stats`; their text names them for VoiceOver.
    public var statViews: [Int : DetailStatView]
    /// Captioned images after the stats, such as equipment screenshots or Pokémon artwork.
    public var pictures: [(imageName: String, caption: String?)]
    /// A paragraph after the stats, such as an award's description.
    public var text: String?
    /// Each section's rows, by section ID. A section without rows is empty.
    public var rows: [String : [DetailRow]]

    public init(
        iconName: String? = nil,
        title: String,
        badges: [String] = [],
        stats: [(label: String, value: String)] = [],
        statLinks: [Int : DexDestination] = [:],
        statViews: [Int : DetailStatView] = [:],
        pictures: [(imageName: String, caption: String?)] = [],
        text: String? = nil,
        rows: [String : [DetailRow]] = [:]
    ) {
        self.iconName = iconName
        self.title = title
        self.badges = badges
        self.stats = stats
        self.statLinks = statLinks
        self.statViews = statViews
        self.pictures = pictures
        self.text = text
        self.rows = rows
    }
}

/// A stat drawn as a custom view instead of plain text.
public enum DetailStatView: Sendable {
    /// A row of 16 px game icons, such as a melody's notes or elemental types.
    case icons([String])
    /// A custom view built on the main actor; receives the stat's plain text for accessibility.
    case custom(@MainActor @Sendable (String) -> NSView)
}

/// One titled table of a detail pane.
public struct DetailSectionSpec: Sendable {
    public let id: String
    public let title: String
    public let columns: [DetailColumn]
    /// Names the autosaved column layout and sort; unique per table.
    public let autosaveName: String

    public init(id: String, title: String, columns: [DetailColumn], autosaveName: String) {
        self.id = id
        self.title = title
        self.columns = columns
        self.autosaveName = autosaveName
    }
}

/// A module's detail pane: a header with an icon, title and badges, Get Info–style stats,
/// then a table per section. It loads the navigator's entry off the main thread, again when
/// the game data language changes, and hides empty sections under Hide Empty Panels.
public final class EntryDetailViewController: NSViewController {
    public typealias Load = (Database, GameLanguage, Int) async throws(DatabaseError) -> EntryDetail?

    private let moduleID: DexModuleID
    private let sectionSpecs: [DetailSectionSpec]
    private let load: Load
    private let errorTitle: String
    private let navigator: DexNavigator
    private let settings: DexSettings
    private let database: Result<Database, DatabaseError>
    private let reloadTrigger: (@MainActor () -> String)?

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection", bundle: .module))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let badges = NSStackView()
    private let statsView = StatsGridView()
    private let picturesView = DetailPicturesView()
    private let textField = NSTextField(wrappingLabelWithString: "")
    private var sections: [(spec: DetailSectionSpec, view: DetailSectionView, table: DetailTable)] = []
    private let selectionGroup = DetailSelectionGroup()
    private var statLinks: [Int : DexDestination] = [:]

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: EntryDetailRequest?

    /// - Parameters:
    ///   - load: The entry with the given ID, or `nil` when there's none.
    ///   - errorTitle: Shown when loading fails, such as "Can't Load Decoration".
    public init(
        moduleID: DexModuleID,
        sections: [DetailSectionSpec],
        navigator: DexNavigator,
        errorTitle: String,
        settings: DexSettings? = nil,
        database: Result<Database, DatabaseError>,
        reloadTrigger: (@MainActor () -> String)? = nil,
        load: @escaping Load
    ) {
        self.moduleID = moduleID
        sectionSpecs = sections
        self.load = load
        self.errorTitle = errorTitle
        self.navigator = navigator
        self.settings = settings ?? .shared
        self.database = database
        self.reloadTrigger = reloadTrigger
        super.init(nibName: nil, bundle: nil)
    }

    public convenience init(
        moduleID: DexModuleID,
        sections: [DetailSectionSpec],
        context: DexWindowContext,
        errorTitle: String,
        reloadTrigger: (@MainActor () -> String)? = nil,
        load: @escaping Load
    ) {
        self.init(
            moduleID: moduleID,
            sections: sections,
            navigator: context.navigator,
            errorTitle: errorTitle,
            settings: context.settings,
            database: context.database,
            reloadTrigger: reloadTrigger,
            load: load
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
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
        stackView.addArrangedSubview(picturesView)
        textField.isSelectable = true
        stackView.addArrangedSubview(textField)
        for spec in sectionSpecs {
            let table = DetailTable(title: spec.title, autosaveName: spec.autosaveName, columns: spec.columns, navigator: navigator, selectionGroup: selectionGroup)
            let sectionView = DetailSectionView(title: spec.title, content: table.view)
            stackView.addArrangedSubview(sectionView)
            sections.append((spec, sectionView, table))
        }
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        badges.spacing = 6
        let titleStack = NSStackView(views: [nameField, badges])
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 4
        let header = NSStackView(views: [iconView, titleStack])
        header.alignment = .centerY
        header.spacing = 10
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 32),
            iconView.heightAnchor.constraint(equalToConstant: 32),
        ])
        return header
    }

    private static func view(for stat: DetailStatView, text: String) -> NSView {
        switch stat {
        case .icons(let names):
            let row = NSStackView(views: names.map { name in
                let icon = PixelImageView()
                icon.image = NSImage(named: name)
                NSLayoutConstraint.activate([
                    icon.widthAnchor.constraint(equalToConstant: 16),
                    icon.heightAnchor.constraint(equalToConstant: 16),
                ])
                return icon
            })
            row.spacing = 4
            row.setAccessibilityElement(true)
            row.setAccessibilityRole(.staticText)
            row.setAccessibilityLabel(text)
            return row
        case .custom(let builder):
            return builder(text)
        }
    }

    /// A stat value that opens its destination, styled as a link.
    private func linkButton(_ title: String, tag: Int) -> NSButton {
        let button = NSButton(title: title, target: self, action: #selector(followStatLink(_:)))
        button.isBordered = false
        button.contentTintColor = .linkColor
        button.tag = tag
        return button
    }

    @objc private func followStatLink(_ sender: NSButton) {
        guard let destination = statLinks[sender.tag] else { return }
        navigator.go(to: destination)
    }

    public override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings, reloadTrigger] in
                EntryDetailRequest(
                    destination: navigator.destination,
                    language: settings.gameLanguage,
                    extra: reloadTrigger?()
                )
            }) { [weak self] request in
                // Leaving the module keeps the entry, so coming back doesn't reload it.
                guard let self, request.destination.moduleID == moduleID else { return }
                load(request)
            },
        ]
    }

    public override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    public override func viewWillLayout() {
        super.viewWillLayout()
        // Hide Empty Panels applies as soon as it's switched in Settings.
        let hidesEmptySections = settings.hidesEmptySections
        for (_, view, table) in sections {
            view.isHidden = hidesEmptySections && table.isEmpty
        }
    }

    // MARK: Loading

    private func load(_ request: EntryDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let entryID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let load = load
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let detail = try await load(database, request.language, entryID)
                guard let self, !Task.isCancelled else { return }
                let isSameEntry = shownRequest?.destination.entryID == entryID
                shownRequest = request
                show(detail, keepsScrollPosition: isSameEntry)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ detail: EntryDetail?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        guard let detail else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection", bundle: .module) : errorTitle
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        iconView.image = detail.iconName.flatMap(NSImage.init(named:))
        iconView.isHidden = iconView.image == nil
        nameField.stringValue = detail.title
        badges.setViews(detail.badges.map { BadgeView(text: $0) }, in: .leading)
        statLinks = detail.statLinks
        statsView.setRows(views: detail.stats.enumerated().map { index, stat in
            if detail.statLinks[index] != nil {
                return (stat.label, linkButton(stat.value, tag: index))
            }
            return (stat.label, detail.statViews[index].map { Self.view(for: $0, text: stat.value) } ?? StatsGridView.valueField(stat.value))
        })
        picturesView.setPictures(detail.pictures.map { DetailPicturesView.Picture(imageName: $0.imageName, caption: $0.caption) })
        textField.stringValue = detail.text ?? ""
        textField.isHidden = detail.text == nil
        statsView.isHidden = detail.stats.isEmpty
        for (spec, _, table) in sections {
            table.setRows(detail.rows[spec.id] ?? [], keepsSelection: keepsScrollPosition)
        }
        view.needsLayout = true

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }
}

/// What a detail pane shows, compared to skip reloading when nothing changed.
private struct EntryDetailRequest: Equatable, Sendable {
    let destination: DexDestination
    let language: GameLanguage
    let extra: String?
}
