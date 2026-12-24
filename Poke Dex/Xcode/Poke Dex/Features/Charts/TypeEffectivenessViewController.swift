//
//  TypeEffectivenessViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane interactive 18×18 Type Effectiveness chart supporting Normal & Inverse Battle
/// rules (`DB_NO_VS` / `DB_NO_VS_I`), row/column highlighting, and a dual-type defender inspector.
@MainActor
final class TypeEffectivenessViewController: NSViewController {
    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings

    private let scrollView = NSScrollView()
    private let documentView = FlippedDocumentView()
    private let ruleControl: NSSegmentedControl
    private let readoutLabel = NSTextField(labelWithString: "")
    private let matrixScrollView = NSScrollView()
    private let matrixView = TypeMatrixGridView()

    private let primaryTypePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let secondaryTypePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let defenderPreview = TypeBadgePairView()
    private let defenderRowsStack = NSStackView()

    private struct RestorableState: Codable, Sendable {
        let isInverse: Bool
        let primaryTypeRawValue: Int
        let secondaryTypeRawValue: Int?
    }

    private var normalChart: TypeEffectiveness?
    private var inverseChart: TypeEffectiveness?
    private var typeNames: [PokeType : String] = [:]
    private var isInverseRule = false
    private var selectedPrimaryType: PokeType = .fire
    private var selectedSecondaryType: PokeType?

    private var languageTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    init(database: Result<Database, DatabaseError>, settings: DexSettings? = nil) {
        self.database = database
        self.settings = settings ?? .shared
        self.ruleControl = NSSegmentedControl(
            labels: [
                String(localized: "Normal"),
                String(localized: "Inverse", table: "Dex"),
            ],
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        languageTask?.cancel()
        loadTask?.cancel()
    }

    override func loadView() {
        let root = NSView()
        view = root

        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: root.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
        ])

        documentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = documentView

        let contentStack = NSStackView()
        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 16
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            documentView.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            contentStack.topAnchor.constraint(equalTo: documentView.topAnchor, constant: 20),
            contentStack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor, constant: -24),
            contentStack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor, constant: -20),
        ])

        // 1. Top control bar: Normal / Inverse rule toggle + legend
        ruleControl.selectedSegment = isInverseRule ? 1 : 0
        ruleControl.target = self
        ruleControl.action = #selector(ruleChanged)

        let legend = makeLegendView()
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let topBar = NSStackView(views: [ruleControl, spacer, legend])
        topBar.orientation = .horizontal
        topBar.alignment = .centerY
        topBar.spacing = 12
        contentStack.addArrangedSubview(topBar)
        topBar.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true

        // 2. Interactive readout line
        readoutLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        readoutLabel.textColor = .secondaryLabelColor
        readoutLabel.lineBreakMode = .byTruncatingTail
        contentStack.addArrangedSubview(readoutLabel)

        // 3. 18×18 Type Effectiveness matrix inside a horizontal scroll container
        matrixView.onHighlightChange = { [weak self] attacking, defending, multiplier in
            self?.updateReadout(attacking: attacking, defending: defending, multiplier: multiplier)
        }

        matrixScrollView.documentView = matrixView
        matrixScrollView.hasHorizontalScroller = true
        matrixScrollView.hasVerticalScroller = false
        matrixScrollView.autohidesScrollers = true
        matrixScrollView.borderType = .bezelBorder
        matrixScrollView.drawsBackground = false
        matrixScrollView.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(matrixScrollView)
        NSLayoutConstraint.activate([
            matrixScrollView.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            matrixScrollView.heightAnchor.constraint(equalToConstant: TypeMatrixGridView.totalHeight + 4),
        ])

        // 4. Dual-Type Defender Inspector section
        let inspectorBox = makeDefenderInspectorView()
        contentStack.addArrangedSubview(inspectorBox)
        inspectorBox.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true

        updateReadout(attacking: nil, defending: nil, multiplier: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        loadData(language: settings.gameLanguage)
        languageTask = observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
            self?.loadData(language: language)
        }
    }

    // MARK: - Data Loading

    private var activeChart: TypeEffectiveness? {
        ruleControl.selectedSegment == 1 ? inverseChart : normalChart
    }

    private func loadData(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                let names = try await PokeType.localizedNames(in: db, language: language)
                let normal: TypeEffectiveness
                let inverse: TypeEffectiveness
                if let existingNormal = normalChart, let existingInverse = inverseChart {
                    normal = existingNormal
                    inverse = existingInverse
                } else {
                    async let n = TypeEffectiveness.load(rule: .normal, in: db)
                    async let i = TypeEffectiveness.load(rule: .inverse, in: db)
                    (normal, inverse) = try await (n, i)
                }
                guard !Task.isCancelled else { return }
                self.typeNames = names
                self.normalChart = normal
                self.inverseChart = inverse
                self.applyLoadedData()
            } catch {
                // Keep previous state if reload fails.
            }
        }
    }

    private func applyLoadedData() {
        guard let chart = activeChart else { return }
        matrixView.configure(chart: chart, typeNames: typeNames)
        populateDefenderPopUps()
        rebuildDefenderMatchups()
        updateReadout(
            attacking: matrixView.highlightedAttackingType,
            defending: matrixView.highlightedDefendingType,
            multiplier: matrixView.highlightedMultiplier
        )
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        let snapshot = RestorableState(
            isInverse: isViewLoaded ? (ruleControl.selectedSegment == 1) : isInverseRule,
            primaryTypeRawValue: selectedPrimaryType.rawValue,
            secondaryTypeRawValue: selectedSecondaryType?.rawValue
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        isInverseRule = restored.isInverse
        if let primary = PokeType(rawValue: restored.primaryTypeRawValue) {
            selectedPrimaryType = primary
        }
        selectedSecondaryType = restored.secondaryTypeRawValue.flatMap(PokeType.init(rawValue:))
        guard isViewLoaded else { return }
        ruleControl.selectedSegment = isInverseRule ? 1 : 0
        if !typeNames.isEmpty {
            populateDefenderPopUps()
        }
        if let chart = activeChart {
            matrixView.configure(chart: chart, typeNames: typeNames)
            rebuildDefenderMatchups()
            updateReadout(
                attacking: matrixView.highlightedAttackingType,
                defending: matrixView.highlightedDefendingType,
                multiplier: matrixView.highlightedMultiplier
            )
        }
    }

    // MARK: - Actions

    @objc private func ruleChanged() {
        isInverseRule = ruleControl.selectedSegment == 1
        view.window?.invalidateRestorableState()
        guard let chart = activeChart else { return }
        matrixView.configure(chart: chart, typeNames: typeNames)
        rebuildDefenderMatchups()
        updateReadout(
            attacking: matrixView.highlightedAttackingType,
            defending: matrixView.highlightedDefendingType,
            multiplier: matrixView.highlightedMultiplier
        )
    }

    @objc private func defenderSelectionChanged() {
        if let raw = primaryTypePopUp.selectedItem?.tag, let type = PokeType(rawValue: raw) {
            selectedPrimaryType = type
        }
        if let raw = secondaryTypePopUp.selectedItem?.tag, raw > 0, let type = PokeType(rawValue: raw) {
            selectedSecondaryType = type
        } else {
            selectedSecondaryType = nil
        }
        rebuildDefenderMatchups()
        view.window?.invalidateRestorableState()
    }

    // MARK: - Subview Builders

    private func makeLegendView() -> NSView {
        let items: [(String, NSColor, String)] = [
            ("2×", TypeMatrixGridView.superEffectiveColor, String(localized: "Super Effective")),
            ("½×", TypeMatrixGridView.notVeryEffectiveColor, String(localized: "Not Very Effective")),
            ("0×", TypeMatrixGridView.noEffectColor, String(localized: "No Effect")),
        ]
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 10

        for (badgeText, color, labelText) in items {
            let pill = NSTextField(labelWithString: badgeText)
            pill.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize - 1, weight: .bold)
            pill.textColor = .white
            pill.alignment = .center
            pill.wantsLayer = true
            pill.layer?.backgroundColor = color.cgColor
            pill.layer?.cornerRadius = 4
            pill.translatesAutoresizingMaskIntoConstraints = false
            pill.widthAnchor.constraint(equalToConstant: 26).isActive = true

            let text = NSTextField(labelWithString: labelText)
            text.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            text.textColor = .secondaryLabelColor

            let pair = NSStackView(views: [pill, text])
            pair.orientation = .horizontal
            pair.alignment = .centerY
            pair.spacing = 4
            stack.addArrangedSubview(pair)
        }
        return stack
    }

    private func makeDefenderInspectorView() -> NSView {
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 8
        box.borderWidth = 1
        box.borderColor = .separatorColor
        box.fillColor = .controlBackgroundColor
        box.contentViewMargins = NSSize(width: 14, height: 12)

        let titleLabel = NSTextField(labelWithString: String(localized: "Dual-Type Defender Inspector"))
        titleLabel.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        let primaryLabel = NSTextField(labelWithString: String(localized: "TypeLabel", table: "Dex") + " 1:")
        primaryLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        primaryLabel.textColor = .secondaryLabelColor

        primaryTypePopUp.controlSize = .small
        primaryTypePopUp.target = self
        primaryTypePopUp.action = #selector(defenderSelectionChanged)

        let secondaryLabel = NSTextField(labelWithString: String(localized: "TypeLabel", table: "Dex") + " 2:")
        secondaryLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        secondaryLabel.textColor = .secondaryLabelColor

        secondaryTypePopUp.controlSize = .small
        secondaryTypePopUp.target = self
        secondaryTypePopUp.action = #selector(defenderSelectionChanged)

        let controls = NSStackView(views: [primaryLabel, primaryTypePopUp, secondaryLabel, secondaryTypePopUp, defenderPreview])
        controls.orientation = .horizontal
        controls.alignment = .centerY
        controls.spacing = 8

        defenderRowsStack.orientation = .vertical
        defenderRowsStack.alignment = .leading
        defenderRowsStack.spacing = 6

        let stack = NSStackView(views: [titleLabel, controls, defenderRowsStack])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        if let contentView = box.contentView {
            contentView.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: contentView.topAnchor),
                stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
                stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
                defenderRowsStack.widthAnchor.constraint(equalTo: stack.widthAnchor),
            ])
        }
        return box
    }

    private func populateDefenderPopUps() {
        primaryTypePopUp.removeAllItems()
        for type in PokeType.allCases {
            primaryTypePopUp.addItem(withTitle: typeNames[type] ?? type.englishName)
            primaryTypePopUp.lastItem?.tag = type.rawValue
        }
        primaryTypePopUp.selectItem(withTag: selectedPrimaryType.rawValue)

        secondaryTypePopUp.removeAllItems()
        secondaryTypePopUp.addItem(withTitle: String(localized: "None"))
        secondaryTypePopUp.lastItem?.tag = 0
        for type in PokeType.allCases {
            secondaryTypePopUp.addItem(withTitle: typeNames[type] ?? type.englishName)
            secondaryTypePopUp.lastItem?.tag = type.rawValue
        }
        secondaryTypePopUp.selectItem(withTag: selectedSecondaryType?.rawValue ?? 0)
    }

    private func rebuildDefenderMatchups() {
        let effectiveSecondary = (selectedSecondaryType == selectedPrimaryType) ? nil : selectedSecondaryType
        defenderPreview.configure(primary: selectedPrimaryType, secondary: effectiveSecondary, names: typeNames)

        for view in defenderRowsStack.arrangedSubviews {
            defenderRowsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        guard let chart = activeChart else { return }

        let buckets: [(multiplier: Double, label: String, color: NSColor)] = [
            (4.0, "4×", .systemRed),
            (2.0, "2×", .systemOrange),
            (0.5, "½×", .systemGreen),
            (0.25, "¼×", .systemTeal),
            (0.0, "0×", .secondaryLabelColor),
        ]

        for bucket in buckets {
            let matchingTypes = PokeType.allCases.filter { attacking in
                let value = chart.multiplier(
                    attacking: attacking,
                    defending: selectedPrimaryType,
                    secondary: effectiveSecondary
                )
                return abs(value - bucket.multiplier) < 0.001
            }
            guard !matchingTypes.isEmpty else { continue }

            let multiplierLabel = NSTextField(labelWithString: bucket.label)
            multiplierLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
            multiplierLabel.alignment = .right
            multiplierLabel.textColor = bucket.color
            multiplierLabel.translatesAutoresizingMaskIntoConstraints = false
            multiplierLabel.widthAnchor.constraint(equalToConstant: 32).isActive = true

            let badgesView = makeWrappingBadges(for: matchingTypes)
            let row = NSStackView(views: [multiplierLabel, badgesView])
            row.orientation = .horizontal
            row.alignment = .top
            row.spacing = 10
            defenderRowsStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: defenderRowsStack.widthAnchor).isActive = true
        }
    }

    private func makeWrappingBadges(for types: [PokeType]) -> NSView {
        let vertical = NSStackView()
        vertical.orientation = .vertical
        vertical.alignment = .leading
        vertical.spacing = 4

        let perRow = 9
        var start = 0
        while start < types.count {
            let end = min(start + perRow, types.count)
            let line = NSStackView(views: types[start..<end].map { type in
                let badge = TypeBadgeView()
                badge.configure(type: type, name: typeNames[type] ?? type.englishName)
                return badge
            })
            line.orientation = .horizontal
            line.alignment = .centerY
            line.spacing = 4
            vertical.addArrangedSubview(line)
            start = end
        }
        return vertical
    }

    private func updateReadout(attacking: PokeType?, defending: PokeType?, multiplier: Double?) {
        if let attacking, let defending, let multiplier {
            let atkName = typeNames[attacking] ?? attacking.englishName
            let defName = typeNames[defending] ?? defending.englishName
            let formatted = Self.formatMultiplier(multiplier)
            readoutLabel.stringValue = "\(String(localized: "MoveType", table: "Dex")): \(atkName)  →  \(String(localized: "Defender", table: "Dex")): \(defName)  =  \(formatted)"
            readoutLabel.textColor = .labelColor
        } else if let attacking {
            let atkName = typeNames[attacking] ?? attacking.englishName
            readoutLabel.stringValue = "\(String(localized: "MoveType", table: "Dex")): \(atkName)"
            readoutLabel.textColor = .labelColor
        } else if let defending {
            let defName = typeNames[defending] ?? defending.englishName
            readoutLabel.stringValue = "\(String(localized: "Defender", table: "Dex")): \(defName)"
            readoutLabel.textColor = .labelColor
        } else {
            readoutLabel.stringValue = String(localized: "Click a cell or header to lock row and column highlights.")
            readoutLabel.textColor = .secondaryLabelColor
        }
    }

    fileprivate static func formatMultiplier(_ value: Double) -> String {
        if abs(value - 2.0) < 0.001 { return "2×" }
        if abs(value - 0.5) < 0.001 { return "½×" }
        if abs(value) < 0.001 { return "0×" }
        return "1×"
    }
}

// MARK: - Interactive 18×18 Matrix View

@MainActor
private final class TypeMatrixGridView: NSView {
    static let superEffectiveColor = NSColor(srgbRed: 0.18, green: 0.62, blue: 0.34, alpha: 1)
    static let notVeryEffectiveColor = NSColor(srgbRed: 0.80, green: 0.24, blue: 0.24, alpha: 1)
    static let noEffectColor = NSColor(srgbRed: 0.32, green: 0.34, blue: 0.38, alpha: 1)

    static let rowHeaderWidth: CGFloat = 82
    static let colHeaderHeight: CGFloat = 30
    static let cellWidth: CGFloat = 44
    static let cellHeight: CGFloat = 28

    static var totalWidth: CGFloat {
        rowHeaderWidth + CGFloat(PokeType.allCases.count) * cellWidth
    }

    static var totalHeight: CGFloat {
        colHeaderHeight + CGFloat(PokeType.allCases.count) * cellHeight
    }

    var onHighlightChange: ((PokeType?, PokeType?, Double?) -> Void)?

    private var chart: TypeEffectiveness?
    private var typeNames: [PokeType : String] = [:]

    private var lockedRow: Int?
    private var lockedCol: Int?
    private var hoveredRow: Int?
    private var hoveredCol: Int?

    override var isFlipped: Bool { true }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.totalWidth, height: Self.totalHeight)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.totalWidth, height: Self.totalHeight))
        setAccessibilityElement(true)
        setAccessibilityRole(.grid)
        setAccessibilityLabel(String(localized: "TypeEff", table: "Dex"))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(chart: TypeEffectiveness, typeNames: [PokeType : String]) {
        self.chart = chart
        self.typeNames = typeNames
        frame.size = intrinsicContentSize
        needsDisplay = true
    }

    private var activeRow: Int? { hoveredRow ?? lockedRow }
    private var activeCol: Int? { hoveredCol ?? lockedCol }

    var highlightedAttackingType: PokeType? {
        guard let row = activeRow, PokeType.allCases.indices.contains(row) else { return nil }
        return PokeType.allCases[row]
    }

    var highlightedDefendingType: PokeType? {
        guard let col = activeCol, PokeType.allCases.indices.contains(col) else { return nil }
        return PokeType.allCases[col]
    }

    var highlightedMultiplier: Double? {
        guard let chart, let atk = highlightedAttackingType, let def = highlightedDefendingType else { return nil }
        return chart.multiplier(attacking: atk, defending: def)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        let options: NSTrackingArea.Options = [.mouseEnteredAndExited, .mouseMoved, .activeInKeyWindow, .inVisibleRect]
        addTrackingArea(NSTrackingArea(rect: bounds, options: options, owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let (row, col) = cellIndex(at: point)
        if hoveredRow != row || hoveredCol != col {
            hoveredRow = row
            hoveredCol = col
            needsDisplay = true
            notifyHighlight()
        }
    }

    override func mouseExited(with event: NSEvent) {
        if hoveredRow != nil || hoveredCol != nil {
            hoveredRow = nil
            hoveredCol = nil
            needsDisplay = true
            notifyHighlight()
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let (row, col) = cellIndex(at: point)
        if row == nil && col == nil {
            lockedRow = nil
            lockedCol = nil
        } else if lockedRow == row && lockedCol == col {
            lockedRow = nil
            lockedCol = nil
        } else {
            lockedRow = row
            lockedCol = col
        }
        needsDisplay = true
        notifyHighlight()
    }

    private func cellIndex(at point: NSPoint) -> (row: Int?, col: Int?) {
        let count = PokeType.allCases.count
        let row: Int? = if point.y >= Self.colHeaderHeight {
            {
                let idx = Int((point.y - Self.colHeaderHeight) / Self.cellHeight)
                return (0..<count).contains(idx) ? idx : nil
            }()
        } else {
            nil
        }
        let col: Int? = if point.x >= Self.rowHeaderWidth {
            {
                let idx = Int((point.x - Self.rowHeaderWidth) / Self.cellWidth)
                return (0..<count).contains(idx) ? idx : nil
            }()
        } else {
            nil
        }
        return (row, col)
    }

    private func notifyHighlight() {
        let atk = highlightedAttackingType
        let def = highlightedDefendingType
        let mult = highlightedMultiplier
        if let atk, let def, let mult {
            let atkName = typeNames[atk] ?? atk.englishName
            let defName = typeNames[def] ?? def.englishName
            toolTip = "\(atkName) → \(defName): \(TypeEffectivenessViewController.formatMultiplier(mult))"
        } else {
            toolTip = nil
        }
        onHighlightChange?(atk, def, mult)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        NSColor.controlBackgroundColor.setFill()
        dirtyRect.fill()

        let types = PokeType.allCases
        let count = types.count

        // Alternating subtle row stripes for legibility
        for row in 0..<count where row % 2 == 1 {
            let y = Self.colHeaderHeight + CGFloat(row) * Self.cellHeight
            let rowRect = NSRect(x: 0, y: y, width: Self.totalWidth, height: Self.cellHeight)
            NSColor.labelColor.withAlphaComponent(0.035).setFill()
            rowRect.fill()
        }

        // Highlight locked & hovered row/column bands
        drawHighlightBand(row: lockedRow, col: lockedCol, alpha: 0.14)
        if hoveredRow != lockedRow || hoveredCol != lockedCol {
            drawHighlightBand(row: hoveredRow, col: hoveredCol, alpha: 0.08)
        }

        // Corner header
        let cornerRect = NSRect(x: 0, y: 0, width: Self.rowHeaderWidth, height: Self.colHeaderHeight)
        let cornerStyle = NSMutableParagraphStyle()
        cornerStyle.alignment = .center
        let cornerAttrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .medium),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: cornerStyle,
        ]
        let cornerText = String(localized: "Atk ╲ Def") as NSString
        let cornerSize = cornerText.size(withAttributes: cornerAttrs)
        cornerText.draw(
            in: NSRect(
                x: cornerRect.minX + 2,
                y: cornerRect.midY - cornerSize.height / 2,
                width: cornerRect.width - 4,
                height: cornerSize.height
            ),
            withAttributes: cornerAttrs
        )

        // Column headers (Defending types)
        for (col, type) in types.enumerated() {
            let rect = NSRect(
                x: Self.rowHeaderWidth + CGFloat(col) * Self.cellWidth + 2,
                y: 4,
                width: Self.cellWidth - 4,
                height: Self.colHeaderHeight - 8
            )
            let fullName = typeNames[type] ?? type.englishName
            let label = shortTypeLabel(fullName)
            drawTypePill(in: rect, type: type, text: label, fontSize: 10)
        }

        // Row headers (Attacking types)
        for (row, type) in types.enumerated() {
            let rect = NSRect(
                x: 4,
                y: Self.colHeaderHeight + CGFloat(row) * Self.cellHeight + 3,
                width: Self.rowHeaderWidth - 8,
                height: Self.cellHeight - 6
            )
            let fullName = typeNames[type] ?? type.englishName
            drawTypePill(in: rect, type: type, text: fullName, fontSize: 11)
        }

        // Grid cells
        if let chart {
            for (row, attacking) in types.enumerated() {
                for (col, defending) in types.enumerated() {
                    let cellRect = NSRect(
                        x: Self.rowHeaderWidth + CGFloat(col) * Self.cellWidth,
                        y: Self.colHeaderHeight + CGFloat(row) * Self.cellHeight,
                        width: Self.cellWidth,
                        height: Self.cellHeight
                    )
                    guard cellRect.intersects(dirtyRect) else { continue }
                    let mult = chart.multiplier(attacking: attacking, defending: defending)
                    drawMultiplierCell(in: cellRect, multiplier: mult)
                }
            }
        }

        // Subtle grid lines
        NSColor.separatorColor.withAlphaComponent(0.35).setStroke()
        let gridPath = NSBezierPath()
        gridPath.lineWidth = 0.5
        for row in 0...count {
            let y = Self.colHeaderHeight + CGFloat(row) * Self.cellHeight
            gridPath.move(to: NSPoint(x: 0, y: y))
            gridPath.line(to: NSPoint(x: Self.totalWidth, y: y))
        }
        for col in 0...count {
            let x = Self.rowHeaderWidth + CGFloat(col) * Self.cellWidth
            gridPath.move(to: NSPoint(x: x, y: 0))
            gridPath.line(to: NSPoint(x: x, y: Self.totalHeight))
        }
        gridPath.stroke()

        // Crisp accent border around locked/hovered intersection cell
        if let row = activeRow, let col = activeCol {
            let focusRect = NSRect(
                x: Self.rowHeaderWidth + CGFloat(col) * Self.cellWidth + 1,
                y: Self.colHeaderHeight + CGFloat(row) * Self.cellHeight + 1,
                width: Self.cellWidth - 2,
                height: Self.cellHeight - 2
            )
            NSColor.controlAccentColor.setStroke()
            let focusPath = NSBezierPath(roundedRect: focusRect, xRadius: 4, yRadius: 4)
            focusPath.lineWidth = 2
            focusPath.stroke()
        }
    }

    private func drawHighlightBand(row: Int?, col: Int?, alpha: CGFloat) {
        NSColor.controlAccentColor.withAlphaComponent(alpha).setFill()
        if let row {
            let y = Self.colHeaderHeight + CGFloat(row) * Self.cellHeight
            NSRect(x: 0, y: y, width: Self.totalWidth, height: Self.cellHeight).fill()
        }
        if let col {
            let x = Self.rowHeaderWidth + CGFloat(col) * Self.cellWidth
            NSRect(x: x, y: 0, width: Self.cellWidth, height: Self.totalHeight).fill()
        }
    }

    private func drawTypePill(in rect: NSRect, type: PokeType, text: String, fontSize: CGFloat) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
        type.badgeColor.setFill()
        path.fill()

        NSColor.black.withAlphaComponent(0.15).setStroke()
        path.lineWidth = 0.5
        path.stroke()

        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        let attrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
            .foregroundColor: type.foregroundColor,
            .paragraphStyle: style,
        ]
        let nsText = text as NSString
        let size = nsText.size(withAttributes: attrs)
        nsText.draw(
            in: NSRect(
                x: rect.minX + 2,
                y: rect.midY - size.height / 2,
                width: rect.width - 4,
                height: size.height
            ),
            withAttributes: attrs
        )
    }

    private func drawMultiplierCell(in cellRect: NSRect, multiplier: Double) {
        let badgeColor: NSColor?
        let label: String
        if abs(multiplier - 2.0) < 0.001 {
            badgeColor = Self.superEffectiveColor
            label = "2×"
        } else if abs(multiplier - 0.5) < 0.001 {
            badgeColor = Self.notVeryEffectiveColor
            label = "½×"
        } else if abs(multiplier) < 0.001 {
            badgeColor = Self.noEffectColor
            label = "0×"
        } else {
            badgeColor = nil
            label = "·"
        }

        let style = NSMutableParagraphStyle()
        style.alignment = .center

        if let badgeColor {
            let pillRect = cellRect.insetBy(dx: 5, dy: 4)
            let path = NSBezierPath(roundedRect: pillRect, xRadius: 4, yRadius: 4)
            badgeColor.setFill()
            path.fill()

            let attrs: [NSAttributedString.Key : Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold),
                .foregroundColor: NSColor.white,
                .paragraphStyle: style,
            ]
            let nsLabel = label as NSString
            let size = nsLabel.size(withAttributes: attrs)
            nsLabel.draw(
                in: NSRect(
                    x: pillRect.minX,
                    y: pillRect.midY - size.height / 2,
                    width: pillRect.width,
                    height: size.height
                ),
                withAttributes: attrs
            )
        } else {
            let attrs: [NSAttributedString.Key : Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: .regular),
                .foregroundColor: NSColor.quaternaryLabelColor,
                .paragraphStyle: style,
            ]
            let nsLabel = label as NSString
            let size = nsLabel.size(withAttributes: attrs)
            nsLabel.draw(
                in: NSRect(
                    x: cellRect.minX,
                    y: cellRect.midY - size.height / 2,
                    width: cellRect.width,
                    height: size.height
                ),
                withAttributes: attrs
            )
        }
    }

    /// Keeps CJK 1–3 character type names intact while abbreviating long Latin names to 3 chars for narrow columns.
    private func shortTypeLabel(_ name: String) -> String {
        guard name.count > 4 else { return name }
        return String(name.prefix(3))
    }
}

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}
