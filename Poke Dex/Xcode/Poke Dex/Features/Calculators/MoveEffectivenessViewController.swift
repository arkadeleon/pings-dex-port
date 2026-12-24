//
//  MoveEffectivenessViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane Move Effectiveness Calculator (`Form_App_MoveEffectCalculator`):
/// pick 1–4 attacking move types to analyze offensive coverage across all Pokémon (and abilities).
@MainActor
final class MoveEffectivenessViewController: NSViewController {
    private static let super4xStyle = TableCellStyle(
        background: DexColor(214, 244, 224),
        textColor: DexColor(14, 108, 48),
        isBold: true
    )
    private static let super2xStyle = TableCellStyle(
        background: DexColor(230, 247, 236),
        textColor: DexColor(28, 128, 64),
        isBold: true
    )
    private static let resistedStyle = TableCellStyle(
        background: DexColor(253, 236, 230),
        textColor: DexColor(186, 62, 32),
        isBold: true
    )
    private static let immuneStyle = TableCellStyle(
        background: DexColor(232, 234, 238),
        textColor: DexColor(90, 94, 104),
        isBold: true
    )

    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let navigator: DexNavigator
    private let listState: ListState

    private var typePopUps: [NSPopUpButton] = []
    private let ruleControl: NSSegmentedControl
    private let includeAbilitiesCheckbox: NSButton
    private let tierControl: NSSegmentedControl
    private let summaryLabel = NSTextField(labelWithString: "")

    private let table: ListTable<MoveCoverageEntry>
    private var typeNames: [PokeType : String] = [:]
    private var normalChart: TypeEffectiveness?
    private var inverseChart: TypeEffectiveness?
    private var allTargets: [MoveCoverageTarget] = []

    private struct RestorableState: Codable, Sendable {
        let moveTypeRawValues: [Int?]
        let isInverse: Bool
        let includeAbilities: Bool
        let tierRawValue: Int
    }

    private var selectedMoveTypes: [PokeType?] = [.ice, .ground, nil, nil]
    private var isInverseRule = false
    private var includeAbilities = true
    private var selectedTier: MoveCoverageTier = .all
    private var currentSummary: MoveCoverageSummary = .empty

    private var languageTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    init(
        navigator: DexNavigator,
        listState: ListState,
        database: Result<Database, DatabaseError>,
        settings: DexSettings? = nil
    ) {
        self.navigator = navigator
        self.listState = listState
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
        self.includeAbilitiesCheckbox = NSButton(
            checkboxWithTitle: String(localized: "Include Abilities"),
            target: nil,
            action: nil
        )
        self.tierControl = NSSegmentedControl(
            labels: [
                String(localized: "All"),
                String(localized: "Super Effective"),
                String(localized: "Neutral"),
                String(localized: "Resisted"),
                String(localized: "No Effect"),
            ],
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )

        var namesRef: (@MainActor () -> [PokeType : String])!
        self.table = ListTable<MoveCoverageEntry>(
            autosaveName: "MoveEffectivenessResults",
            columns: Self.makeColumns(typeNamesProvider: { namesRef() }),
            id: \.id,
            fitsRows: false
        )

        super.init(nibName: nil, bundle: nil)

        namesRef = { [weak self] in self?.typeNames ?? [:] }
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

        let controlsBox = makeControlsBox()
        controlsBox.translatesAutoresizingMaskIntoConstraints = false

        tierControl.selectedSegment = selectedTier.rawValue
        tierControl.controlSize = .small
        tierControl.target = self
        tierControl.action = #selector(tierChanged)

        summaryLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        summaryLabel.textColor = .secondaryLabelColor
        summaryLabel.lineBreakMode = .byTruncatingTail

        let filterBar = NSStackView(views: [tierControl, summaryLabel])
        filterBar.orientation = .horizontal
        filterBar.alignment = .centerY
        filterBar.spacing = 12
        filterBar.translatesAutoresizingMaskIntoConstraints = false

        table.scrollView.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(controlsBox)
        root.addSubview(filterBar)
        root.addSubview(table.scrollView)

        NSLayoutConstraint.activate([
            controlsBox.topAnchor.constraint(equalTo: root.topAnchor, constant: 12),
            controlsBox.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            controlsBox.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),

            filterBar.topAnchor.constraint(equalTo: controlsBox.bottomAnchor, constant: 10),
            filterBar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            filterBar.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -16),

            table.scrollView.topAnchor.constraint(equalTo: filterBar.bottomAnchor, constant: 10),
            table.scrollView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            table.scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            table.scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
        ])
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        table.bindLinks(to: navigator) { entry, columnID in
            switch columnID {
            case "name": DexDestination(module: .pokemon, entryID: entry.target.pokemonID)
            case "ability" where entry.target.abilityID > 0: DexDestination(module: .ability, entryID: entry.target.abilityID)
            default: nil
            }
        }

        table.isIncluded = { [weak self] entry in
            self?.matchesFilter(entry) ?? true
        }

        loadData(language: settings.gameLanguage)

        languageTask = observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
            self?.loadData(language: language)
        }

        searchTask = observeChanges({ [listState] in listState.searchText }) { [weak self] _ in
            self?.applyTableFilter()
        }
    }

    // MARK: - Subview Builders

    private func makeControlsBox() -> NSBox {
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 8
        box.borderWidth = 1
        box.borderColor = .separatorColor
        box.fillColor = .controlBackgroundColor
        box.contentViewMargins = NSSize(width: 14, height: 12)

        let moveRow = NSStackView()
        moveRow.orientation = .horizontal
        moveRow.alignment = .centerY
        moveRow.spacing = 10

        let moveTitle = NSTextField(labelWithString: String(localized: "MoveType", table: "Dex") + ":")
        moveTitle.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        moveTitle.textColor = .secondaryLabelColor
        moveRow.addArrangedSubview(moveTitle)

        typePopUps.removeAll()
        for index in 0..<4 {
            let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
            popUp.controlSize = .small
            popUp.tag = index
            popUp.target = self
            popUp.action = #selector(moveTypeChanged(_:))
            popUp.widthAnchor.constraint(greaterThanOrEqualToConstant: 108).isActive = true
            typePopUps.append(popUp)
            moveRow.addArrangedSubview(popUp)
        }

        let resetButton = NSButton(
            title: String(localized: "Reset", table: "Dex"),
            target: self,
            action: #selector(resetMoves)
        )
        resetButton.controlSize = .small
        resetButton.bezelStyle = .push
        moveRow.addArrangedSubview(resetButton)

        ruleControl.selectedSegment = isInverseRule ? 1 : 0
        ruleControl.controlSize = .small
        ruleControl.target = self
        ruleControl.action = #selector(optionsChanged)

        includeAbilitiesCheckbox.state = includeAbilities ? .on : .off
        includeAbilitiesCheckbox.controlSize = .small
        includeAbilitiesCheckbox.target = self
        includeAbilitiesCheckbox.action = #selector(optionsChanged)

        let optionsRow = NSStackView(views: [ruleControl, includeAbilitiesCheckbox])
        optionsRow.orientation = .horizontal
        optionsRow.alignment = .centerY
        optionsRow.spacing = 14

        let stack = NSStackView(views: [moveRow, optionsRow])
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
                stack.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor),
            ])
        }
        return box
    }

    // MARK: - Data Loading & Evaluation

    private func loadData(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                async let names = PokeType.localizedNames(in: db, language: language)
                async let targets = MoveCoverageTarget.loadAll(in: db, language: language)
                let normal: TypeEffectiveness
                let inverse: TypeEffectiveness
                if let n = normalChart, let i = inverseChart {
                    normal = n
                    inverse = i
                } else {
                    async let n = TypeEffectiveness.load(rule: .normal, in: db)
                    async let i = TypeEffectiveness.load(rule: .inverse, in: db)
                    (normal, inverse) = try await (n, i)
                }
                let (loadedNames, loadedTargets) = try await (names, targets)
                guard !Task.isCancelled else { return }

                self.typeNames = loadedNames
                self.allTargets = loadedTargets
                self.normalChart = normal
                self.inverseChart = inverse
                self.populateTypePopUps()
                self.recalculate()
            } catch {
                // Keep previous state on reload failure.
            }
        }
    }

    private func populateTypePopUps() {
        for (index, popUp) in typePopUps.enumerated() {
            popUp.removeAllItems()
            if index > 0 {
                popUp.addItem(withTitle: String(localized: "None"))
                popUp.lastItem?.tag = 0
            }
            for type in PokeType.allCases {
                popUp.addItem(withTitle: typeNames[type] ?? type.englishName)
                popUp.lastItem?.tag = type.rawValue
            }
            let current = selectedMoveTypes[index]
            if let current {
                popUp.selectItem(withTag: current.rawValue)
            } else {
                popUp.selectItem(at: 0)
            }
        }
    }

    private func recalculate() {
        let isInverse = ruleControl.selectedSegment == 1
        includeAbilitiesCheckbox.isEnabled = !isInverse
        guard let chart = isInverse ? inverseChart : normalChart else { return }

        let activeMoves = selectedMoveTypes.compactMap { $0 }
        let includeAbilities = !isInverse && includeAbilitiesCheckbox.state == .on

        let summary = MoveEffectivenessEngine.evaluate(
            moveTypes: activeMoves,
            targets: allTargets,
            rule: isInverse ? .inverse : .normal,
            includeAbilities: includeAbilities,
            chart: chart
        )
        currentSummary = summary
        updateTierLabels()
        table.setRows(summary.entries)
        updateCounts()
    }

    private func updateTierLabels() {
        let s = currentSummary
        tierControl.setLabel("\(String(localized: "All")) (\(s.total))", forSegment: 0)
        tierControl.setLabel("\(String(localized: "Super Effective")) (\(s.superEffectiveCount))", forSegment: 1)
        tierControl.setLabel("\(String(localized: "Neutral")) (\(s.neutralCount))", forSegment: 2)
        tierControl.setLabel("\(String(localized: "Resisted")) (\(s.resistedCount))", forSegment: 3)
        tierControl.setLabel("\(String(localized: "No Effect")) (\(s.immuneCount))", forSegment: 4)

        if s.total > 0 {
            let sePct = Int((Double(s.superEffectiveCount) / Double(s.total) * 100).rounded())
            let neutOrBetterPct = Int((Double(s.superEffectiveCount + s.neutralCount) / Double(s.total) * 100).rounded())
            summaryLabel.stringValue = "\(sePct)% 2×/4×  ·  \(neutOrBetterPct)% ≥1×"
        } else {
            summaryLabel.stringValue = ""
        }
    }

    private func applyTableFilter() {
        table.isIncluded = { [weak self] entry in
            self?.matchesFilter(entry) ?? true
        }
        updateCounts()
    }

    private func updateCounts() {
        listState.totalCount = table.sourceRows.count
        listState.shownCount = table.rows.count
    }

    private func matchesFilter(_ entry: MoveCoverageEntry) -> Bool {
        if selectedTier != .all && entry.tier != selectedTier {
            return false
        }
        let query = listState.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return listState.matchesSearch(entry.target.name)
            || listState.matchesSearch(entry.target.abilityName)
            || listState.matchesSearch(String(entry.target.dexNumber))
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        let snapshot = RestorableState(
            moveTypeRawValues: selectedMoveTypes.map { $0?.rawValue },
            isInverse: isViewLoaded ? (ruleControl.selectedSegment == 1) : isInverseRule,
            includeAbilities: isViewLoaded ? (includeAbilitiesCheckbox.state == .on) : includeAbilities,
            tierRawValue: selectedTier.rawValue
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        var restoredMoves: [PokeType?] = [nil, nil, nil, nil]
        for index in 0..<min(4, restored.moveTypeRawValues.count) {
            restoredMoves[index] = restored.moveTypeRawValues[index].flatMap(PokeType.init(rawValue:))
        }
        if restoredMoves[0] == nil {
            restoredMoves[0] = .ice
        }
        selectedMoveTypes = restoredMoves
        isInverseRule = restored.isInverse
        includeAbilities = restored.includeAbilities
        selectedTier = MoveCoverageTier(rawValue: restored.tierRawValue) ?? .all

        guard isViewLoaded else { return }
        ruleControl.selectedSegment = isInverseRule ? 1 : 0
        includeAbilitiesCheckbox.state = includeAbilities ? .on : .off
        tierControl.selectedSegment = selectedTier.rawValue
        if !typeNames.isEmpty {
            populateTypePopUps()
            recalculate()
        }
    }

    // MARK: - Actions

    @objc private func moveTypeChanged(_ sender: NSPopUpButton) {
        let index = sender.tag
        guard selectedMoveTypes.indices.contains(index) else { return }
        let raw = sender.selectedItem?.tag ?? 0
        selectedMoveTypes[index] = raw > 0 ? PokeType(rawValue: raw) : nil
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func optionsChanged() {
        isInverseRule = ruleControl.selectedSegment == 1
        includeAbilities = includeAbilitiesCheckbox.state == .on
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func tierChanged() {
        selectedTier = MoveCoverageTier(rawValue: tierControl.selectedSegment) ?? .all
        applyTableFilter()
        view.window?.invalidateRestorableState()
    }

    @objc private func resetMoves() {
        selectedMoveTypes = [.ice, .ground, nil, nil]
        isInverseRule = false
        includeAbilities = true
        ruleControl.selectedSegment = 0
        includeAbilitiesCheckbox.state = .on
        selectedTier = .all
        tierControl.selectedSegment = 0
        populateTypePopUps()
        recalculate()
        view.window?.invalidateRestorableState()
    }

    // MARK: - Table Columns

    private static func makeColumns(
        typeNamesProvider: @escaping @MainActor () -> [PokeType : String]
    ) -> [TableColumnSpec<MoveCoverageEntry>] {
        [
            .identifier("dex", width: 48, \.target.dexNumber),
            .text("name", title: String(localized: "Pokemon", table: "Dex"), width: 190, isHideable: false, icon: \.target.smallIconName, \.target.name),
            TableColumnSpec(
                id: "types",
                title: String(localized: "TypeLabel", table: "Dex"),
                width: 124,
                minWidth: 100,
                cell: { entry in
                    let names = typeNamesProvider()
                    let text: String = if let sec = entry.target.secondaryType {
                        "\(names[entry.target.primaryType] ?? entry.target.primaryType.englishName) / \(names[sec] ?? sec.englishName)"
                    } else {
                        names[entry.target.primaryType] ?? entry.target.primaryType.englishName
                    }
                    return .custom(text: text) { _ in
                        let view = TypeBadgePairView()
                        view.configure(primary: entry.target.primaryType, secondary: entry.target.secondaryType, names: names)
                        return view
                    }
                },
                areInIncreasingOrder: { lhs, rhs in
                    if lhs.target.primaryType.rawValue != rhs.target.primaryType.rawValue {
                        return lhs.target.primaryType.rawValue < rhs.target.primaryType.rawValue
                    }
                    return (lhs.target.secondaryType?.rawValue ?? 0) < (rhs.target.secondaryType?.rawValue ?? 0)
                }
            ),
            .text("ability", title: String(localized: "Ability", table: "Dex"), width: 140, \.target.abilityName),
            TableColumnSpec(
                id: "bestMove",
                title: String(localized: "Best Move Type"),
                width: 96,
                minWidth: 72,
                cell: { entry in
                    let names = typeNamesProvider()
                    let text = names[entry.bestAttackingType] ?? entry.bestAttackingType.englishName
                    return .custom(text: text) { _ in
                        let view = TypeBadgePairView()
                        view.configure(primary: entry.bestAttackingType, secondary: nil, names: names)
                        return view
                    }
                },
                areInIncreasingOrder: { $0.bestAttackingType.rawValue < $1.bestAttackingType.rawValue }
            ),
            TableColumnSpec(
                id: "multiplier",
                title: String(localized: "Effectiveness"),
                width: 84,
                minWidth: 64,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.formattedMultiplier) },
                areInIncreasingOrder: { $0.bestMultiplier < $1.bestMultiplier },
                style: { entry in
                    if entry.bestMultiplier >= 3.99 { return super4xStyle }
                    if entry.bestMultiplier >= 1.99 { return super2xStyle }
                    if entry.bestMultiplier >= 0.99 { return nil }
                    if entry.bestMultiplier > 0.001 { return resistedStyle }
                    return immuneStyle
                }
            ),
        ]
    }
}
