//
//  ArmorDetailViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The selected armor piece: a header with who can wear it, its stats and resistances, its
/// skill points and materials as form `q` shows them, then the pieces of its set with the
/// set's totals.
final class ArmorDetailViewController: NSViewController {
    private let navigator: Navigator
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let badges = NSStackView()
    private let statsView = StatsGridView()
    private let picturesView = EquipmentPicturesView()
    private let setTotalField = NSTextField(wrappingLabelWithString: "")
    private var sections: [(section: ArmorDetailSection, view: DetailSectionView, table: DetailTable)] = []
    private let selectionGroup = DetailSelectionGroup()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: ArmorDetailRequest?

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
        stackView.addArrangedSubview(statsView)
        stackView.addArrangedSubview(picturesView)
        for section in ArmorDetailSection.allCases {
            let table = DetailTable(title: section.title, autosaveName: section.autosaveName, columns: section.columns, navigator: navigator, selectionGroup: selectionGroup)
            var content = table.view
            if section == .set {
                setTotalField.textColor = .secondaryLabelColor
                let stack = NSStackView(views: [table.view, setTotalField])
                stack.orientation = .vertical
                stack.alignment = .leading
                stack.spacing = 6
                table.view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
                content = stack
            }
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

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                ArmorDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                // Leaving the module keeps the piece, so coming back doesn't reload it.
                guard request.destination.module == .armor else { return }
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
    }

    // MARK: Loading

    private func load(_ request: ArmorDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let armorID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let sections = sections.map(\.section)
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                var content: ArmorDetailContent?
                if let armor = try await Armor.find(armorID, in: database, language: request.language) {
                    let set = try await Armor.set(of: armor, in: database, language: request.language)
                    var rows: [ArmorDetailSection: [DetailRow]] = [:]
                    for section in sections {
                        rows[section] = try await section.rows(for: armor, set: set, in: database, language: request.language)
                    }
                    content = ArmorDetailContent(armor: armor, set: set, rows: rows)
                }
                guard let self, !Task.isCancelled else { return }
                let isSamePiece = shownRequest?.destination.entryID == armorID
                shownRequest = request
                show(content, keepsScrollPosition: isSamePiece)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ content: ArmorDetailContent?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Armor")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        let armor = content.armor
        iconView.image = NSImage(named: armor.iconName)
        nameField.stringValue = armor.name
        let badgeTexts = [BadgeView.rarity(armor.rarity), armor.part.title]
            + [ArmorWearer.classTitle(armor.classRestriction), ArmorWearer.genderTitle(armor.genderRestriction)].compactMap { $0 }
        badges.setViews(badgeTexts.map { BadgeView(text: $0) }, in: .leading)
        statsView.setRows(views: [
            (String(localized: "Defense", table: "Dex"), Self.valueField(NumberText.dashForZero(armor.defense))),
            (String(localized: "MaxDefense", table: "Dex"), Self.valueField(NumberText.dashForZero(armor.maxDefense))),
            (String(localized: "Resistances"), Self.resistanceRow(armor.resistances)),
            (String(localized: "Slot", table: "Dex"), Self.valueField(NumberText.dashForZero(armor.slots))),
            (String(localized: "ProducePx", table: "Dex"), Self.valueField(armor.price.formatted())),
        ])
        // The set's pictures for each gender that can wear the piece, as form `q`'s male and
        // female picture boxes (`Amr_ImgFile` + `_M` / `_F`).
        picturesView.setPictures([1, 2].filter { armor.genderRestriction == 0 || armor.genderRestriction == $0 }.map { gender in
            EquipmentPicturesView.Picture(imageName: armor.setImage + (gender == 1 ? "_M" : "_F"), caption: ArmorWearer.genderTitle(gender))
        })
        for (section, _, table) in sections {
            table.setRows(content.rows[section] ?? [], keepsSelection: keepsScrollPosition)
        }
        setTotalField.stringValue = Self.setTotal(content.set)
        view.needsLayout = true

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    private static func valueField(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.isSelectable = true
        return field
    }

    /// The five resistances as form `q`'s grid shows them: each element's icon, then the value
    /// on the exe's color ramp.
    private static func resistanceRow(_ resistances: [Int]) -> NSView {
        let items = zip(ResistanceShade.iconNames, resistances).enumerated().map { index, element -> NSView in
            let icon = PixelImageView()
            icon.image = NSImage(named: element.0)
            let value = ShadedValueView(text: NumberText.signedOrDash(element.1), style: ResistanceShade.style(for: element.1))
            let item = NSStackView(views: [icon, value])
            item.spacing = 3
            item.setAccessibilityElement(true)
            item.setAccessibilityRole(.staticText)
            item.setAccessibilityLabel("\(ResistanceShade.titles[index]) \(NumberText.signedOrDash(element.1))")
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 16),
                icon.heightAnchor.constraint(equalToConstant: 16),
            ])
            return item
        }
        let row = NSStackView(views: items)
        row.spacing = 10
        return row
    }

    /// "Total: Def. 5–125 · Fire +2 · …", the set's summed defense range and resistances.
    private static func setTotal(_ set: [Armor]) -> String {
        let defense = set.map(\.defense).reduce(0, +)
        let maxDefense = set.map(\.maxDefense).reduce(0, +)
        let resistances = (0..<5).map { index in set.map { $0.resistances[index] }.reduce(0, +) }
        let parts = ["\(String(localized: "Defense", table: "Dex")) \(defense)–\(maxDefense)"]
            + zip(ResistanceShade.titles, resistances).map { "\($0.0) \(NumberText.signedOrDash($0.1))" }
        return String(localized: "Total: \(parts.joined(separator: " · "))")
    }
}

/// A loaded piece, its set and its tables.
private nonisolated struct ArmorDetailContent: Sendable {
    let armor: Armor
    let set: [Armor]
    let rows: [ArmorDetailSection: [DetailRow]]
}

/// What the armor detail shows, compared to skip reloading when nothing changed.
private nonisolated struct ArmorDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}

/// A number on a rounded fill, as a shaded table cell draws it.
private final class ShadedValueView: NSView {
    private let field: NSTextField
    private let style: TableCellStyle?

    init(text: String, style: TableCellStyle?) {
        field = NSTextField(labelWithString: text)
        self.style = style
        super.init(frame: .zero)
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.textColor = style?.textColor?.nsColor ?? .labelColor
        field.alignment = .center
        field.translatesAutoresizingMaskIntoConstraints = false
        addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            field.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            field.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            field.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 30),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let background = style?.background else { return }
        background.nsColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 4, yRadius: 4).fill()
    }
}
