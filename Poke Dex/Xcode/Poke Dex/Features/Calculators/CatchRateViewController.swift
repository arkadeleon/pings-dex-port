//
//  CatchRateViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane Catch Rate Calculator (`Form_App_CatchRateCalculator`):
/// evaluates capture probability, Critical Capture chance, and 50%/90%/99% throw counts across all 27 Poké Balls.
@MainActor
final class CatchRateViewController: NSViewController {
    private static let guaranteedStyle = TableCellStyle(
        background: DexColor(214, 244, 224),
        textColor: DexColor(14, 108, 48),
        isBold: true
    )
    private static let highChanceStyle = TableCellStyle(
        background: DexColor(232, 246, 236),
        textColor: DexColor(26, 124, 62),
        isBold: true
    )
    private static let lowChanceStyle = TableCellStyle(
        background: DexColor(253, 236, 230),
        textColor: DexColor(186, 62, 32),
        isBold: true
    )

    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let navigator: DexNavigator
    private let listState: ListState

    private let pokemonPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let catchRateBadge = NSTextField(labelWithString: "")
    private let foeLevelField = NSTextField(string: "50")
    private let foeLevelStepper = NSStepper()
    private let selfLevelField = NSTextField(string: "50")
    private let selfLevelStepper = NSStepper()
    private let turnField = NSTextField(string: "1")
    private let turnStepper = NSStepper()

    private let hpSlider = NSSlider(value: 100, minValue: 1, maxValue: 100, target: nil, action: nil)
    private let hpPercentLabel = NSTextField(labelWithString: "100%")
    private let statusPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let statusBadge = StatusBadgeView()

    private let nightCaveCheckbox: NSButton
    private let surfingCheckbox: NSButton
    private let fishingCheckbox: NSButton
    private let caughtBeforeCheckbox: NSButton
    private let sameSpeciesDiffGenderCheckbox: NSButton

    private let table: ListTable<CatchRateBallResult>
    private struct RestorableState: Codable, Sendable {
        let selectedPokemonID: Int
        let foeLevel: Int
        let selfLevel: Int
        let turn: Int
        let remainingHPPercent: Int
        let statusTag: Int
        let isNightOrCave: Bool
        let isSurfing: Bool
        let isFishing: Bool
        let isCaughtBefore: Bool
        let isSameSpeciesDifferentGender: Bool
    }

    private var allPokemon: [CatchRatePokemon] = []
    private var ballNames: [PokeBallKind : String] = [:]
    private var selectedPokemonID: Int = 150 // Mewtwo (classic catch-rate benchmark; falls back to first if missing)
    private var pendingRestoredState: RestorableState?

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

        self.nightCaveCheckbox = NSButton(
            checkboxWithTitle: "\(String(localized: "Night", table: "Dex")) / \(String(localized: "Cave", table: "Dex"))",
            target: nil,
            action: nil
        )
        self.surfingCheckbox = NSButton(
            checkboxWithTitle: String(localized: "Surfing", table: "Dex"),
            target: nil,
            action: nil
        )
        self.fishingCheckbox = NSButton(
            checkboxWithTitle: String(localized: "Fishing", table: "Dex"),
            target: nil,
            action: nil
        )
        self.caughtBeforeCheckbox = NSButton(
            checkboxWithTitle: String(localized: "CaughtBefore", table: "Dex"),
            target: nil,
            action: nil
        )
        self.sameSpeciesDiffGenderCheckbox = NSButton(
            checkboxWithTitle: "\(String(localized: "SameSpecies", table: "Dex")) & \(String(localized: "DifferentGender", table: "Dex"))",
            target: nil,
            action: nil
        )

        self.table = ListTable<CatchRateBallResult>(
            autosaveName: "CatchRateBallResults",
            columns: Self.makeColumns(),
            id: \.id,
            fitsRows: false
        )

        super.init(nibName: nil, bundle: nil)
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
        table.scrollView.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(controlsBox)
        root.addSubview(table.scrollView)

        NSLayoutConstraint.activate([
            controlsBox.topAnchor.constraint(equalTo: root.topAnchor, constant: 12),
            controlsBox.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            controlsBox.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),

            table.scrollView.topAnchor.constraint(equalTo: controlsBox.bottomAnchor, constant: 12),
            table.scrollView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            table.scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            table.scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
        ])
        applyPendingRestoredStateIfNeeded()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        table.bindLinks(to: navigator) { row, columnID in
            columnID == "ball" ? DexDestination(module: .item, entryID: row.ball.itemID) : nil
        }

        table.isIncluded = { [weak self] row in
            self?.matchesSearch(row) ?? true
        }

        loadData(language: settings.gameLanguage)

        languageTask = observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
            self?.loadData(language: language)
        }

        searchTask = observeChanges({ [listState] in listState.searchText }) { [weak self] _ in
            self?.applyFilter()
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

        // Row 1: Pokémon + Catch Rate + Levels + Turn
        pokemonPopUp.controlSize = .small
        pokemonPopUp.target = self
        pokemonPopUp.action = #selector(pokemonChanged)
        pokemonPopUp.widthAnchor.constraint(greaterThanOrEqualToConstant: 190).isActive = true

        let openDexButton = NSButton(
            title: String(localized: "Show in Pokédex"),
            target: self,
            action: #selector(openSelectedPokemon)
        )
        openDexButton.controlSize = .small
        openDexButton.bezelStyle = .push

        catchRateBadge.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        catchRateBadge.textColor = .secondaryLabelColor

        configureNumericInput(field: foeLevelField, stepper: foeLevelStepper, min: 1, max: 100, value: 50, width: 42)
        configureNumericInput(field: selfLevelField, stepper: selfLevelStepper, min: 1, max: 100, value: 50, width: 42)
        configureNumericInput(field: turnField, stepper: turnStepper, min: 1, max: 30, value: 1, width: 38)

        let row1 = NSStackView(views: [
            makeSecondaryLabel(String(localized: "Pokemon", table: "Dex") + ":"),
            pokemonPopUp,
            openDexButton,
            catchRateBadge,
        ])
        row1.orientation = .horizontal
        row1.alignment = .centerY
        row1.spacing = 8

        let row2 = NSStackView(views: [
            makeSecondaryLabel(String(localized: "FoeLv", table: "Dex") + ":"),
            makeStepperPair(foeLevelField, foeLevelStepper),
            makeSecondaryLabel(String(localized: "SelfLv", table: "Dex") + ":"),
            makeStepperPair(selfLevelField, selfLevelStepper),
            makeSecondaryLabel(String(localized: "Turn", table: "Dex") + ":"),
            makeStepperPair(turnField, turnStepper),
        ])
        row2.orientation = .horizontal
        row2.alignment = .centerY
        row2.spacing = 10

        // Row 3: Remaining HP % slider + 1% shortcut + Status picker + StatusBadgeView
        hpSlider.controlSize = .small
        hpSlider.isContinuous = true
        hpSlider.target = self
        hpSlider.action = #selector(hpSliderChanged)
        hpSlider.widthAnchor.constraint(equalToConstant: 160).isActive = true

        hpPercentLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        hpPercentLabel.alignment = .right
        hpPercentLabel.widthAnchor.constraint(equalToConstant: 40).isActive = true

        let oneHPButton = NSButton(
            title: "1%",
            target: self,
            action: #selector(setOnePercentHP)
        )
        oneHPButton.controlSize = .small
        oneHPButton.bezelStyle = .push

        statusPopUp.controlSize = .small
        statusPopUp.addItem(withTitle: String(localized: "None"))
        statusPopUp.lastItem?.tag = -1
        for (index, status) in StatusCondition.allCases.enumerated() {
            statusPopUp.addItem(withTitle: status.title)
            statusPopUp.lastItem?.tag = index
        }
        statusPopUp.target = self
        statusPopUp.action = #selector(conditionsChanged)
        statusBadge.isHidden = true

        let row3 = NSStackView(views: [
            makeSecondaryLabel(String(localized: "RemainingHPPct", table: "Dex") + ":"),
            hpSlider,
            hpPercentLabel,
            oneHPButton,
            makeSecondaryLabel(String(localized: "Status") + ":"),
            statusPopUp,
            statusBadge,
        ])
        row3.orientation = .horizontal
        row3.alignment = .centerY
        row3.spacing = 8

        // Row 4: Environmental / conditional ball checkboxes
        for cb in [nightCaveCheckbox, surfingCheckbox, fishingCheckbox, caughtBeforeCheckbox, sameSpeciesDiffGenderCheckbox] {
            cb.controlSize = .small
            cb.target = self
            cb.action = #selector(conditionsChanged)
        }

        let row4 = NSStackView(views: [
            nightCaveCheckbox,
            surfingCheckbox,
            fishingCheckbox,
            caughtBeforeCheckbox,
            sameSpeciesDiffGenderCheckbox,
        ])
        row4.orientation = .horizontal
        row4.alignment = .centerY
        row4.spacing = 12

        let stack = NSStackView(views: [row1, row2, row3, row4])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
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

    private func makeSecondaryLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func configureNumericInput(
        field: NSTextField,
        stepper: NSStepper,
        min: Int,
        max: Int,
        value: Int,
        width: CGFloat
    ) {
        field.controlSize = .small
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        field.alignment = .right
        field.integerValue = value
        field.target = self
        field.action = #selector(numericFieldChanged(_:))
        field.widthAnchor.constraint(equalToConstant: width).isActive = true

        stepper.controlSize = .small
        stepper.minValue = Double(min)
        stepper.maxValue = Double(max)
        stepper.increment = 1
        stepper.integerValue = value
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = #selector(stepperChanged(_:))
    }

    private func makeStepperPair(_ field: NSTextField, _ stepper: NSStepper) -> NSStackView {
        let pair = NSStackView(views: [field, stepper])
        pair.orientation = .horizontal
        pair.alignment = .centerY
        pair.spacing = 2
        return pair
    }

    // MARK: - Data Loading & Calculation

    private var selectedPokemon: CatchRatePokemon? {
        allPokemon.first { $0.id == selectedPokemonID } ?? allPokemon.first
    }

    private func loadData(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                async let pokemon = CatchRatePokemon.loadAll(in: db, language: language)
                async let balls = PokeBallKind.localizedNames(in: db, language: language)
                let (loadedPokemon, loadedBalls) = try await (pokemon, balls)
                guard !Task.isCancelled else { return }

                self.allPokemon = loadedPokemon
                self.ballNames = loadedBalls
                self.populatePokemonPopUp()
                self.recalculate()
            } catch {
                // Keep previous state on reload failure.
            }
        }
    }

    private func populatePokemonPopUp() {
        pokemonPopUp.removeAllItems()
        for mon in allPokemon {
            pokemonPopUp.addItem(withTitle: "#\(mon.dexNumber) \(mon.name)")
            pokemonPopUp.lastItem?.tag = mon.id
        }
        if !pokemonPopUp.selectItem(withTag: selectedPokemonID) {
            pokemonPopUp.selectItem(at: 0)
            selectedPokemonID = pokemonPopUp.selectedItem?.tag ?? 1
        }
    }

    private func currentConditions() -> CatchRateConditions {
        let statusTag = statusPopUp.selectedItem?.tag ?? -1
        let status = StatusCondition.allCases.indices.contains(statusTag) ? StatusCondition.allCases[statusTag] : nil
        return CatchRateConditions(
            foeLevel: max(1, min(foeLevelStepper.integerValue, 100)),
            selfLevel: max(1, min(selfLevelStepper.integerValue, 100)),
            remainingHPPercent: max(1, min(hpSlider.integerValue, 100)),
            status: status,
            turn: max(1, min(turnStepper.integerValue, 30)),
            isNightOrCave: nightCaveCheckbox.state == .on,
            isSurfing: surfingCheckbox.state == .on,
            isFishing: fishingCheckbox.state == .on,
            isCaughtBefore: caughtBeforeCheckbox.state == .on,
            isSameSpeciesDifferentGender: sameSpeciesDiffGenderCheckbox.state == .on
        )
    }

    private func recalculate() {
        guard let mon = selectedPokemon else { return }
        let conditions = currentConditions()

        catchRateBadge.stringValue = "\(String(localized: "CatchRate", table: "Dex")): \(mon.catchRate)  ·  \(String(format: "%.1f", mon.weightKg)) kg"

        if let status = conditions.status {
            statusBadge.configure(status: status)
            statusBadge.isHidden = false
        } else {
            statusBadge.isHidden = true
        }

        let results = CatchRateEngine.evaluateAll(pokemon: mon, conditions: conditions, ballNames: ballNames)
        table.setRows(results)
        updateCounts()
    }

    private func applyFilter() {
        table.isIncluded = { [weak self] row in
            self?.matchesSearch(row) ?? true
        }
        updateCounts()
    }

    private func updateCounts() {
        listState.totalCount = table.sourceRows.count
        listState.shownCount = table.rows.count
    }

    private func matchesSearch(_ row: CatchRateBallResult) -> Bool {
        let query = listState.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return listState.matchesSearch(row.name) || listState.matchesSearch(row.modifierDescription)
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        if let pending = pendingRestoredState {
            return try? JSONEncoder().encode(pending)
        }
        let snapshot = RestorableState(
            selectedPokemonID: selectedPokemonID,
            foeLevel: max(1, min(foeLevelStepper.integerValue, 100)),
            selfLevel: max(1, min(selfLevelStepper.integerValue, 100)),
            turn: max(1, min(turnStepper.integerValue, 30)),
            remainingHPPercent: max(1, min(hpSlider.integerValue, 100)),
            statusTag: statusPopUp.selectedItem?.tag ?? -1,
            isNightOrCave: nightCaveCheckbox.state == .on,
            isSurfing: surfingCheckbox.state == .on,
            isFishing: fishingCheckbox.state == .on,
            isCaughtBefore: caughtBeforeCheckbox.state == .on,
            isSameSpeciesDifferentGender: sameSpeciesDiffGenderCheckbox.state == .on
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        selectedPokemonID = restored.selectedPokemonID
        pendingRestoredState = restored
        if isViewLoaded {
            applyPendingRestoredStateIfNeeded()
            if !allPokemon.isEmpty {
                populatePokemonPopUp()
                recalculate()
            }
        }
    }

    private func applyPendingRestoredStateIfNeeded() {
        guard let restored = pendingRestoredState else { return }
        pendingRestoredState = nil

        let foeLevel = max(1, min(restored.foeLevel, 100))
        foeLevelField.integerValue = foeLevel
        foeLevelStepper.integerValue = foeLevel

        let selfLevel = max(1, min(restored.selfLevel, 100))
        selfLevelField.integerValue = selfLevel
        selfLevelStepper.integerValue = selfLevel

        let turn = max(1, min(restored.turn, 30))
        turnField.integerValue = turn
        turnStepper.integerValue = turn

        let hp = max(1, min(restored.remainingHPPercent, 100))
        hpSlider.integerValue = hp
        hpPercentLabel.stringValue = "\(hp)%"

        if !statusPopUp.selectItem(withTag: restored.statusTag) {
            statusPopUp.selectItem(withTag: -1)
        }
        nightCaveCheckbox.state = restored.isNightOrCave ? .on : .off
        surfingCheckbox.state = restored.isSurfing ? .on : .off
        fishingCheckbox.state = restored.isFishing ? .on : .off
        caughtBeforeCheckbox.state = restored.isCaughtBefore ? .on : .off
        sameSpeciesDiffGenderCheckbox.state = restored.isSameSpeciesDifferentGender ? .on : .off
    }

    // MARK: - Actions

    @objc private func pokemonChanged() {
        selectedPokemonID = pokemonPopUp.selectedItem?.tag ?? 1
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func openSelectedPokemon() {
        navigator.go(to: DexDestination(module: .pokemon, entryID: selectedPokemonID))
    }

    @objc private func hpSliderChanged() {
        let pct = max(1, min(hpSlider.integerValue, 100))
        hpPercentLabel.stringValue = "\(pct)%"
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func setOnePercentHP() {
        hpSlider.integerValue = 1
        hpPercentLabel.stringValue = "1%"
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func stepperChanged(_ sender: NSStepper) {
        if sender === foeLevelStepper {
            foeLevelField.integerValue = sender.integerValue
        } else if sender === selfLevelStepper {
            selfLevelField.integerValue = sender.integerValue
        } else if sender === turnStepper {
            turnField.integerValue = sender.integerValue
        }
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func numericFieldChanged(_ sender: NSTextField) {
        if sender === foeLevelField {
            let clamped = max(1, min(sender.integerValue, 100))
            sender.integerValue = clamped
            foeLevelStepper.integerValue = clamped
        } else if sender === selfLevelField {
            let clamped = max(1, min(sender.integerValue, 100))
            sender.integerValue = clamped
            selfLevelStepper.integerValue = clamped
        } else if sender === turnField {
            let clamped = max(1, min(sender.integerValue, 30))
            sender.integerValue = clamped
            turnStepper.integerValue = clamped
        }
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func conditionsChanged() {
        recalculate()
        view.window?.invalidateRestorableState()
    }

    // MARK: - Table Columns

    private static func makeColumns() -> [TableColumnSpec<CatchRateBallResult>] {
        [
            .text("ball", title: String(localized: "Pokeball", table: "Dex"), width: 170, isHideable: false, icon: \.ball.iconName, \.name),
            TableColumnSpec(
                id: "factor",
                title: String(localized: "BallCatchFactor", table: "Dex"),
                width: 96,
                minWidth: 68,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.modifierDescription) }
            ),
            TableColumnSpec(
                id: "probability",
                title: String(localized: "CatchRatePercentage", table: "Dex"),
                width: 112,
                minWidth: 84,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { row in
                    .text(String(format: "%.2f%%", row.probability * 100.0))
                },
                areInIncreasingOrder: { $0.probability < $1.probability },
                style: { row in
                    if row.probability >= 0.9999 { return guaranteedStyle }
                    if row.probability >= 0.50 { return highChanceStyle }
                    if row.probability < 0.05 { return lowChanceStyle }
                    return nil
                }
            ),
            TableColumnSpec(
                id: "crit",
                title: String(localized: "Critical Capture"),
                width: 108,
                minWidth: 80,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { row in
                    if row.criticalCaptureChance <= 0.0001 { return .text("–") }
                    return .text(String(format: "%.2f%%", row.criticalCaptureChance * 100.0))
                },
                areInIncreasingOrder: { $0.criticalCaptureChance < $1.criticalCaptureChance }
            ),
            TableColumnSpec(
                id: "balls50",
                title: "50%",
                width: 68,
                minWidth: 50,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.ballsFor50.map(String.init) ?? "–") },
                areInIncreasingOrder: { ($0.ballsFor50 ?? Int.max) < ($1.ballsFor50 ?? Int.max) }
            ),
            TableColumnSpec(
                id: "balls90",
                title: "90%",
                width: 68,
                minWidth: 50,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.ballsFor90.map(String.init) ?? "–") },
                areInIncreasingOrder: { ($0.ballsFor90 ?? Int.max) < ($1.ballsFor90 ?? Int.max) }
            ),
            TableColumnSpec(
                id: "balls99",
                title: "99%",
                width: 68,
                minWidth: 50,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.ballsFor99.map(String.init) ?? "–") },
                areInIncreasingOrder: { ($0.ballsFor99 ?? Int.max) < ($1.ballsFor99 ?? Int.max) }
            ),
        ]
    }
}
