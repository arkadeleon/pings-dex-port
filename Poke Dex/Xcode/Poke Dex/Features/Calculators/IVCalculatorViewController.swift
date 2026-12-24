//
//  IVCalculatorViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane IV & Hidden Power Calculator (`Form_App_IVCalculator`):
/// supports multi-level stat + EV observations to narrow exact IV bounds (`0...31`).
@MainActor
final class IVCalculatorViewController: NSViewController {
    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let navigator: DexNavigator

    private let scrollView = NSScrollView()
    private let documentView = IVFlippedView()
    private let pokemonPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let naturePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let observationsStack = NSStackView()
    private let resultsGrid = NSGridView()
    private let hiddenPowerBadgesStack = NSStackView()
    private let statusWarningLabel = NSTextField(labelWithString: "")

    private var statBaseLabels: [PokeStat : NSTextField] = [:]
    private var statNatureLabels: [PokeStat : NSTextField] = [:]
    private var statRangeLabels: [PokeStat : NSTextField] = [:]
    private var statDetailLabels: [PokeStat : NSTextField] = [:]

    private struct RestorableObservation: Codable, Sendable {
        let level: Int
        let stats: [Int]
        let evs: [Int]
    }

    private struct RestorableState: Codable, Sendable {
        let selectedPokemonID: Int
        let selectedNatureID: Int
        let observations: [RestorableObservation]
    }

    private var observationRows: [IVObservationRowView] = []
    private var pendingRestoredObservations: [RestorableObservation]?
    private var allPokemon: [IVPokemon] = []
    private var allNatures: [Nature] = []
    private var typeNames: [PokeType : String] = [:]
    private var selectedPokemonID: Int = 1
    private var selectedNatureID: Int = 1

    private var languageTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    init(
        navigator: DexNavigator,
        database: Result<Database, DatabaseError>,
        settings: DexSettings? = nil
    ) {
        self.navigator = navigator
        self.database = database
        self.settings = settings ?? .shared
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
            contentStack.topAnchor.constraint(equalTo: documentView.topAnchor, constant: 18),
            contentStack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor, constant: -24),
            contentStack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor, constant: -20),
        ])

        let selectorBox = makeSelectorBox()
        let observationsBox = makeObservationsBox()
        let resultsBox = makeResultsBox()

        for box in [selectorBox, observationsBox, resultsBox] {
            contentStack.addArrangedSubview(box)
            box.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        loadData(language: settings.gameLanguage)
        languageTask = observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
            self?.loadData(language: language)
        }
    }

    // MARK: - Subview Builders

    private func makeSelectorBox() -> NSBox {
        let box = makeCardBox()

        pokemonPopUp.controlSize = .small
        pokemonPopUp.target = self
        pokemonPopUp.action = #selector(pokemonChanged)
        pokemonPopUp.widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true

        let openDexButton = NSButton(
            title: String(localized: "Show in Pokédex"),
            target: self,
            action: #selector(openSelectedPokemon)
        )
        openDexButton.controlSize = .small
        openDexButton.bezelStyle = .push

        naturePopUp.controlSize = .small
        naturePopUp.target = self
        naturePopUp.action = #selector(natureChanged)
        naturePopUp.widthAnchor.constraint(greaterThanOrEqualToConstant: 190).isActive = true

        let addRowButton = NSButton(
            title: String(localized: "Add Level Row"),
            target: self,
            action: #selector(addObservationRow)
        )
        addRowButton.controlSize = .small
        addRowButton.bezelStyle = .push

        let resetButton = NSButton(
            title: String(localized: "Reset", table: "Dex"),
            target: self,
            action: #selector(resetObservations)
        )
        resetButton.controlSize = .small
        resetButton.bezelStyle = .push

        let row1 = NSStackView(views: [
            makeSecondaryLabel(String(localized: "Pokemon", table: "Dex") + ":"),
            pokemonPopUp,
            openDexButton,
            makeSecondaryLabel(String(localized: "NT", table: "Dex") + ":"),
            naturePopUp,
        ])
        row1.orientation = .horizontal
        row1.alignment = .centerY
        row1.spacing = 8

        let row2 = NSStackView(views: [addRowButton, resetButton])
        row2.orientation = .horizontal
        row2.alignment = .centerY
        row2.spacing = 8

        let stack = NSStackView(views: [row1, row2])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        embed(stack, in: box)
        return box
    }

    private func makeObservationsBox() -> NSBox {
        let box = makeCardBox()

        let title = NSTextField(labelWithString: String(localized: "Observed Stats & EVs"))
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        observationsStack.orientation = .vertical
        observationsStack.alignment = .leading
        observationsStack.spacing = 10

        let stack = NSStackView(views: [title, observationsStack])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        embed(stack, in: box)
        return box
    }

    private func makeResultsBox() -> NSBox {
        let box = makeCardBox()

        let title = NSTextField(labelWithString: String(localized: "Result", table: "Dex"))
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        statusWarningLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        statusWarningLabel.textColor = .systemRed
        statusWarningLabel.isHidden = true

        resultsGrid.rowSpacing = 6
        resultsGrid.columnSpacing = 14
        resultsGrid.yPlacement = .center

        let headerViews: [NSView] = [
            makeGridHeader(String(localized: "Stat")),
            makeGridHeader(String(localized: "BS_Short", table: "Dex")),
            makeGridHeader(String(localized: "NT", table: "Dex")),
            makeGridHeader(String(localized: "IV", table: "Dex")),
            makeGridHeader(""),
        ]
        resultsGrid.addRow(with: headerViews)

        for stat in PokeStat.allCases {
            let nameLabel = NSTextField(labelWithString: stat.title)
            nameLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)

            let baseLabel = NSTextField(labelWithString: "–")
            baseLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
            baseLabel.textColor = .secondaryLabelColor
            baseLabel.alignment = .right

            let natureLabel = NSTextField(labelWithString: "–")
            natureLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
            natureLabel.textColor = .secondaryLabelColor
            natureLabel.alignment = .center

            let rangeLabel = NSTextField(labelWithString: "0–31")
            rangeLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .bold)
            rangeLabel.alignment = .right
            rangeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 72).isActive = true

            let detailLabel = NSTextField(labelWithString: "")
            detailLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            detailLabel.textColor = .secondaryLabelColor

            statBaseLabels[stat] = baseLabel
            statNatureLabels[stat] = natureLabel
            statRangeLabels[stat] = rangeLabel
            statDetailLabels[stat] = detailLabel
            resultsGrid.addRow(with: [nameLabel, baseLabel, natureLabel, rangeLabel, detailLabel])
        }

        let divider = NSBox()
        divider.boxType = .separator

        let hpTitle = NSTextField(labelWithString: String(localized: "HiddenPower", table: "Dex") + ":")
        hpTitle.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        hpTitle.textColor = .secondaryLabelColor

        hiddenPowerBadgesStack.orientation = .vertical
        hiddenPowerBadgesStack.alignment = .leading
        hiddenPowerBadgesStack.spacing = 4

        let hpRow = NSStackView(views: [hpTitle, hiddenPowerBadgesStack])
        hpRow.orientation = .horizontal
        hpRow.alignment = .top
        hpRow.spacing = 10

        let stack = NSStackView(views: [title, statusWarningLabel, resultsGrid, divider, hpRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        embed(stack, in: box)
        divider.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        return box
    }

    private func makeCardBox() -> NSBox {
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 8
        box.borderWidth = 1
        box.borderColor = .separatorColor
        box.fillColor = .controlBackgroundColor
        box.contentViewMargins = NSSize(width: 14, height: 12)
        return box
    }

    private func embed(_ child: NSView, in box: NSBox) {
        child.translatesAutoresizingMaskIntoConstraints = false
        guard let contentView = box.contentView else { return }
        contentView.addSubview(child)
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: contentView.topAnchor),
            child.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
        ])
    }

    private func makeSecondaryLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func makeGridHeader(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    // MARK: - Data Loading

    private var selectedPokemon: IVPokemon? {
        allPokemon.first { $0.id == selectedPokemonID } ?? allPokemon.first
    }

    private var selectedNature: Nature? {
        allNatures.first { $0.id == selectedNatureID } ?? allNatures.first
    }

    private func loadData(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                async let pokemon = IVPokemon.loadAll(in: db, language: language)
                async let natures = Nature.all(in: db, language: language)
                async let names = PokeType.localizedNames(in: db, language: language)
                let (loadedPokemon, loadedNatures, loadedNames) = try await (pokemon, natures, names)
                guard !Task.isCancelled else { return }

                let isInitialLoad = self.allPokemon.isEmpty
                self.allPokemon = loadedPokemon
                self.allNatures = loadedNatures
                self.typeNames = loadedNames
                self.populateSelectors()

                if isInitialLoad {
                    if let pending = self.pendingRestoredObservations, !pending.isEmpty {
                        self.pendingRestoredObservations = nil
                        self.applyRestoredObservations(pending)
                    } else {
                        self.resetObservations()
                    }
                } else {
                    self.recalculate()
                }
            } catch {
                // Keep previous state on reload failure.
            }
        }
    }

    private func populateSelectors() {
        pokemonPopUp.removeAllItems()
        for mon in allPokemon {
            pokemonPopUp.addItem(withTitle: "#\(mon.dexNumber) \(mon.name)")
            pokemonPopUp.lastItem?.tag = mon.id
        }
        if !pokemonPopUp.selectItem(withTag: selectedPokemonID) {
            pokemonPopUp.selectItem(at: 0)
            selectedPokemonID = pokemonPopUp.selectedItem?.tag ?? 1
        }

        naturePopUp.removeAllItems()
        for nature in allNatures {
            let suffix: String
            if let inc = nature.increasedStat, let dec = nature.decreasedStat {
                suffix = " (+\(inc.title) / −\(dec.title))"
            } else {
                suffix = ""
            }
            naturePopUp.addItem(withTitle: nature.name + suffix)
            naturePopUp.lastItem?.tag = nature.id
        }
        if !naturePopUp.selectItem(withTag: selectedNatureID) {
            naturePopUp.selectItem(at: 0)
            selectedNatureID = naturePopUp.selectedItem?.tag ?? 1
        }
    }

    // MARK: - Observation Rows

    private func appendObservationRow(level: Int, prefillWithPerfectIVs: Bool) {
        let row = IVObservationRowView(level: level)
        if prefillWithPerfectIVs, let mon = selectedPokemon {
            let nature = selectedNature
            var stats: [PokeStat : Int] = [:]
            for stat in PokeStat.allCases {
                stats[stat] = IVCalculatorEngine.statValue(
                    stat: stat,
                    base: mon.baseStats[stat],
                    level: level,
                    iv: 31,
                    ev: 0,
                    natureMultiplier: nature?.multiplier(for: stat) ?? 1.0
                )
            }
            row.setStats(stats, evs: [:])
        }
        row.onChange = { [weak self] in
            self?.recalculate()
            self?.view.window?.invalidateRestorableState()
        }
        row.onRemove = { [weak self, weak row] in
            guard let self, let row else { return }
            self.removeObservationRow(row)
        }
        observationRows.append(row)
        observationsStack.addArrangedSubview(row)
        updateRemoveButtons()
        recalculate()
    }

    private func removeObservationRow(_ row: IVObservationRowView) {
        guard observationRows.count > 1, let idx = observationRows.firstIndex(where: { $0 === row }) else { return }
        observationRows.remove(at: idx)
        observationsStack.removeArrangedSubview(row)
        row.removeFromSuperview()
        updateRemoveButtons()
        recalculate()
        view.window?.invalidateRestorableState()
    }

    private func updateRemoveButtons() {
        let canRemove = observationRows.count > 1
        for row in observationRows {
            row.canRemove = canRemove
        }
    }

    // MARK: - Calculation & Rendering

    private func recalculate() {
        guard let mon = selectedPokemon else { return }
        let nature = selectedNature
        let observations = observationRows.map { $0.observation() }
        let result = IVCalculatorEngine.solve(baseStats: mon.baseStats, nature: nature, observations: observations)

        for stat in PokeStat.allCases {
            statBaseLabels[stat]?.stringValue = "\(mon.baseStats[stat])"

            let mod = nature?.modifier(for: stat) ?? 0
            if mod > 0.01 {
                statNatureLabels[stat]?.stringValue = "+10%"
                statNatureLabels[stat]?.textColor = .systemGreen
            } else if mod < -0.01 {
                statNatureLabels[stat]?.stringValue = "−10%"
                statNatureLabels[stat]?.textColor = .systemRed
            } else {
                statNatureLabels[stat]?.stringValue = "–"
                statNatureLabels[stat]?.textColor = .secondaryLabelColor
            }

            if let statRes = result.statResults[stat] {
                statRangeLabels[stat]?.stringValue = statRes.formattedRange
                if statRes.isPossible {
                    statRangeLabels[stat]?.textColor = statRes.possibleIVs.count == 1 ? .controlAccentColor : .labelColor
                    statDetailLabels[stat]?.stringValue = "(\(statRes.possibleIVs.count))"
                } else {
                    statRangeLabels[stat]?.textColor = .systemRed
                    statDetailLabels[stat]?.stringValue = String(localized: "Impossible stat combination")
                }
            }
        }

        statusWarningLabel.stringValue = String(localized: "Some stats do not match any valid IV (0–31) for the selected Pokémon, Nature, Level, and EVs.")
        statusWarningLabel.isHidden = result.isCompletelyValid

        rebuildHiddenPowerBadges(result.hiddenPowerTypes)
    }

    private func rebuildHiddenPowerBadges(_ types: [PokeType]) {
        for view in hiddenPowerBadgesStack.arrangedSubviews {
            hiddenPowerBadgesStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        guard !types.isEmpty else {
            let noneLabel = NSTextField(labelWithString: "–")
            noneLabel.textColor = .secondaryLabelColor
            hiddenPowerBadgesStack.addArrangedSubview(noneLabel)
            return
        }

        let perRow = 8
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
            hiddenPowerBadgesStack.addArrangedSubview(line)
            start = end
        }
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        let observations: [RestorableObservation]
        if let pending = pendingRestoredObservations {
            observations = pending
        } else {
            observations = observationRows.map { row in
                let obs = row.observation()
                return RestorableObservation(
                    level: obs.level,
                    stats: PokeStat.allCases.map { obs.stats[$0] ?? 1 },
                    evs: PokeStat.allCases.map { obs.evs[$0] ?? 0 }
                )
            }
        }
        let snapshot = RestorableState(
            selectedPokemonID: selectedPokemonID,
            selectedNatureID: selectedNatureID,
            observations: observations
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        selectedPokemonID = restored.selectedPokemonID
        selectedNatureID = restored.selectedNatureID
        pendingRestoredObservations = restored.observations
        if isViewLoaded && !allPokemon.isEmpty {
            populateSelectors()
            if let pending = pendingRestoredObservations, !pending.isEmpty {
                pendingRestoredObservations = nil
                applyRestoredObservations(pending)
            } else {
                recalculate()
            }
        }
    }

    private func applyRestoredObservations(_ restored: [RestorableObservation]) {
        for row in observationRows {
            observationsStack.removeArrangedSubview(row)
            row.removeFromSuperview()
        }
        observationRows.removeAll()
        for item in restored.prefix(6) {
            let row = IVObservationRowView(level: item.level)
            var stats: [PokeStat : Int] = [:]
            var evs: [PokeStat : Int] = [:]
            for (index, stat) in PokeStat.allCases.enumerated() {
                if item.stats.indices.contains(index) {
                    stats[stat] = max(1, item.stats[index])
                }
                if item.evs.indices.contains(index) {
                    evs[stat] = max(0, min(item.evs[index], 252))
                }
            }
            row.setStats(stats, evs: evs)
            row.onChange = { [weak self] in
                self?.recalculate()
                self?.view.window?.invalidateRestorableState()
            }
            row.onRemove = { [weak self, weak row] in
                guard let self, let row else { return }
                self.removeObservationRow(row)
            }
            observationRows.append(row)
            observationsStack.addArrangedSubview(row)
        }
        updateRemoveButtons()
        recalculate()
    }

    // MARK: - Actions

    @objc private func pokemonChanged() {
        selectedPokemonID = pokemonPopUp.selectedItem?.tag ?? 1
        resetObservations()
        view.window?.invalidateRestorableState()
    }

    @objc private func natureChanged() {
        selectedNatureID = naturePopUp.selectedItem?.tag ?? 1
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func addObservationRow() {
        guard observationRows.count < 6 else { return }
        let nextLevel = min(100, (observationRows.last?.level ?? 50) + 1)
        appendObservationRow(level: nextLevel, prefillWithPerfectIVs: true)
        view.window?.invalidateRestorableState()
    }

    @objc private func resetObservations() {
        pendingRestoredObservations = nil
        for row in observationRows {
            observationsStack.removeArrangedSubview(row)
            row.removeFromSuperview()
        }
        observationRows.removeAll()
        appendObservationRow(level: 50, prefillWithPerfectIVs: true)
        view.window?.invalidateRestorableState()
    }

    @objc private func openSelectedPokemon() {
        navigator.go(to: DexDestination(module: .pokemon, entryID: selectedPokemonID))
    }
}

// MARK: - Observation Row View

@MainActor
private final class IVObservationRowView: NSView {
    var onChange: (() -> Void)?
    var onRemove: (() -> Void)?

    var canRemove: Bool = false {
        didSet { removeButton.isHidden = !canRemove }
    }

    var level: Int {
        max(1, min(levelField.integerValue, 100))
    }

    private let levelField = NSTextField(string: "50")
    private var statFields: [PokeStat : NSTextField] = [:]
    private var evFields: [PokeStat : NSTextField] = [:]
    private let removeButton = NSButton(title: "−", target: nil, action: nil)

    init(level: Int) {
        super.init(frame: .zero)

        levelField.integerValue = max(1, min(level, 100))
        configureNumericField(levelField, width: 42)

        removeButton.controlSize = .small
        removeButton.bezelStyle = .circular
        removeButton.target = self
        removeButton.action = #selector(removeClicked)
        removeButton.isHidden = true

        let grid = NSGridView()
        grid.rowSpacing = 4
        grid.columnSpacing = 6
        grid.yPlacement = .center
        grid.translatesAutoresizingMaskIntoConstraints = false

        var headerRow: [NSView] = [makeLabel(String(localized: "Level", table: "Dex"))]
        var statRow: [NSView] = [levelField]
        var evRow: [NSView] = [makeLabel(String(localized: "EV_Short", table: "Dex"))]

        for stat in PokeStat.allCases {
            headerRow.append(makeLabel(stat.title))

            let sf = NSTextField(string: "100")
            configureNumericField(sf, width: 50)
            statFields[stat] = sf
            statRow.append(sf)

            let ef = NSTextField(string: "0")
            configureNumericField(ef, width: 50)
            evFields[stat] = ef
            evRow.append(ef)
        }

        headerRow.append(NSView())
        statRow.append(removeButton)
        evRow.append(NSView())

        grid.addRow(with: headerRow)
        grid.addRow(with: statRow)
        grid.addRow(with: evRow)

        addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: topAnchor),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: leadingAnchor),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setStats(_ stats: [PokeStat : Int], evs: [PokeStat : Int]) {
        for stat in PokeStat.allCases {
            statFields[stat]?.integerValue = stats[stat] ?? 0
            evFields[stat]?.integerValue = evs[stat] ?? 0
        }
    }

    func observation() -> IVObservation {
        var stats: [PokeStat : Int] = [:]
        var evs: [PokeStat : Int] = [:]
        for stat in PokeStat.allCases {
            stats[stat] = max(1, statFields[stat]?.integerValue ?? 1)
            evs[stat] = max(0, min(evFields[stat]?.integerValue ?? 0, 252))
        }
        return IVObservation(level: level, stats: stats, evs: evs)
    }

    private func makeLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize - 1, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.alignment = .center
        return label
    }

    private func configureNumericField(_ field: NSTextField, width: CGFloat) {
        field.controlSize = .small
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        field.alignment = .right
        field.target = self
        field.action = #selector(valueEdited)
        field.widthAnchor.constraint(equalToConstant: width).isActive = true
    }

    @objc private func valueEdited() {
        levelField.integerValue = level
        for stat in PokeStat.allCases {
            if let ef = evFields[stat] {
                ef.integerValue = max(0, min(ef.integerValue, 252))
            }
        }
        onChange?()
    }

    @objc private func removeClicked() {
        onRemove?()
    }
}

private final class IVFlippedView: NSView {
    override var isFlipped: Bool { true }
}
