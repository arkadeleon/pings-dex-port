//
//  TargetSpeedViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane Target Speed Calculator (`Form_App_TargetSpeedCalculator`):
/// computes effective in-battle Speed and compares every Pokémon under a configurable opponent build.
@MainActor
final class TargetSpeedViewController: NSViewController {
    private static let movesFirstStyle = TableCellStyle(
        background: DexColor(252, 232, 232),
        textColor: DexColor(178, 42, 42),
        isBold: true
    )
    private static let tieStyle = TableCellStyle(
        background: DexColor(254, 244, 214),
        textColor: DexColor(156, 108, 12),
        isBold: true
    )
    private static let movesAfterStyle = TableCellStyle(
        background: DexColor(224, 245, 230),
        textColor: DexColor(22, 118, 56),
        isBold: true
    )

    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let navigator: DexNavigator
    private let listState: ListState

    // Target controls
    private let pokemonPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let baseSpeedField = NSTextField(string: "100")
    private let baseSpeedStepper = NSStepper()
    private let levelField = NSTextField(string: "50")
    private let levelStepper = NSStepper()
    private let ivField = NSTextField(string: "31")
    private let ivStepper = NSStepper()
    private let evField = NSTextField(string: "252")
    private let evStepper = NSStepper()
    private let naturePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let stagePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let itemPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let abilityPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let tailwindCheckbox: NSButton
    private let paralysisCheckbox: NSButton
    private let trickRoomCheckbox: NSButton

    // Opponent benchmark controls
    private let oppNaturePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let oppIVPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let oppEVPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let oppStagePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let oppScarfCheckbox: NSButton

    // Readout & filter
    private let effectiveSpeedLabel = NSTextField(labelWithString: "")
    private let minBaseSpeedLabel = NSTextField(labelWithString: "")
    private let outcomeControl: NSSegmentedControl

    private let table: ListTable<SpeedComparisonRow>
    private var allPokemon: [SpeedPokemon] = []
    private var typeNames: [PokeType : String] = [:]
    private struct RestorableState: Codable, Sendable {
        let selectedPokemonID: Int
        let baseSpeed: Int
        let level: Int
        let iv: Int
        let ev: Int
        let natureRawValue: Int
        let stage: Int
        let itemRawValue: Int
        let abilityRawValue: Int
        let tailwind: Bool
        let paralyzed: Bool
        let trickRoom: Bool
        let opponentNatureRawValue: Int
        let opponentIV: Int
        let opponentEV: Int
        let opponentStage: Int
        let opponentChoiceScarf: Bool
        let outcomeFilter: Int
    }

    private var selectedPokemonID: Int = 0
    private var pendingRestoredState: RestorableState?
    private var targetBuild = SpeedBuild(baseSpeed: 100, level: 50, iv: 31, ev: 252, nature: .boosting)
    private var opponentTemplate = SpeedBuild(baseSpeed: 100, level: 50, iv: 31, ev: 252, nature: .boosting)
    private var trickRoom = false
    private var selectedOutcomeFilter: Int = 0 // 0 = All, 1 = Moves First, 2 = Tie, 3 = Moves After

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

        self.tailwindCheckbox = NSButton(checkboxWithTitle: String(localized: "Tailwind (×2)"), target: nil, action: nil)
        self.paralysisCheckbox = NSButton(checkboxWithTitle: String(localized: "Paralysis (×0.5)"), target: nil, action: nil)
        self.trickRoomCheckbox = NSButton(checkboxWithTitle: String(localized: "Trick Room"), target: nil, action: nil)
        self.oppScarfCheckbox = NSButton(checkboxWithTitle: String(localized: "Choice Scarf (×1.5)"), target: nil, action: nil)

        self.outcomeControl = NSSegmentedControl(
            labels: [
                String(localized: "All"),
                String(localized: "Moves First"),
                String(localized: "Speed Tie"),
                String(localized: "Moves After"),
            ],
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )

        var namesRef: (@MainActor () -> [PokeType : String])!
        self.table = ListTable<SpeedComparisonRow>(
            autosaveName: "TargetSpeedResults",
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

        outcomeControl.selectedSegment = 0
        outcomeControl.controlSize = .small
        outcomeControl.target = self
        outcomeControl.action = #selector(outcomeFilterChanged)

        let filterBar = NSStackView(views: [outcomeControl])
        filterBar.orientation = .horizontal
        filterBar.alignment = .centerY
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
        applyPendingRestoredStateIfNeeded()
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        table.bindLinks(to: navigator) { row, columnID in
            columnID == "name" ? DexDestination(module: .pokemon, entryID: row.pokemon.id) : nil
        }

        table.isIncluded = { [weak self] row in
            self?.matchesFilter(row) ?? true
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

        // Row 1: Pokémon preset + Base Spe + Level + IV + EV
        pokemonPopUp.controlSize = .small
        pokemonPopUp.target = self
        pokemonPopUp.action = #selector(pokemonPresetChanged)
        pokemonPopUp.widthAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true

        configureNumericInput(field: baseSpeedField, stepper: baseSpeedStepper, min: 1, max: 255, value: 100, step: 1, width: 46)
        configureNumericInput(field: levelField, stepper: levelStepper, min: 1, max: 100, value: 50, step: 1, width: 42)
        configureNumericInput(field: ivField, stepper: ivStepper, min: 0, max: 31, value: 31, step: 1, width: 38)
        configureNumericInput(field: evField, stepper: evStepper, min: 0, max: 252, value: 252, step: 4, width: 46)

        let row1 = NSStackView(views: [
            makeFieldLabel(String(localized: "Pokemon", table: "Dex") + ":"),
            pokemonPopUp,
            makeFieldLabel(String(localized: "BS_Short", table: "Dex") + ":"),
            makeStepperPair(baseSpeedField, baseSpeedStepper),
            makeFieldLabel(String(localized: "Level", table: "Dex") + ":"),
            makeStepperPair(levelField, levelStepper),
            makeFieldLabel(String(localized: "IV_Short", table: "Dex") + ":"),
            makeStepperPair(ivField, ivStepper),
            makeFieldLabel(String(localized: "EV_Short", table: "Dex") + ":"),
            makeStepperPair(evField, evStepper),
        ])
        row1.orientation = .horizontal
        row1.alignment = .centerY
        row1.spacing = 8

        // Row 2: Nature + Stage + Item + Ability
        populateNaturePopUp(naturePopUp, selected: .boosting)
        naturePopUp.target = self
        naturePopUp.action = #selector(inputsChanged)

        populateStagePopUp(stagePopUp, selected: 0)
        stagePopUp.target = self
        stagePopUp.action = #selector(inputsChanged)

        itemPopUp.controlSize = .small
        for item in SpeedItem.allCases {
            itemPopUp.addItem(withTitle: item.title)
            itemPopUp.lastItem?.tag = item.rawValue
        }
        itemPopUp.target = self
        itemPopUp.action = #selector(inputsChanged)

        abilityPopUp.controlSize = .small
        for ability in SpeedAbility.allCases {
            abilityPopUp.addItem(withTitle: ability.title)
            abilityPopUp.lastItem?.tag = ability.rawValue
        }
        abilityPopUp.target = self
        abilityPopUp.action = #selector(inputsChanged)

        let row2 = NSStackView(views: [
            makeFieldLabel(String(localized: "NT", table: "Dex") + ":"),
            naturePopUp,
            makeFieldLabel(String(localized: "Stage", table: "Dex") + ":"),
            stagePopUp,
            makeFieldLabel(String(localized: "Item", table: "Dex") + ":"),
            itemPopUp,
            makeFieldLabel(String(localized: "Ability", table: "Dex") + ":"),
            abilityPopUp,
        ])
        row2.orientation = .horizontal
        row2.alignment = .centerY
        row2.spacing = 8

        // Row 3: Field flags + Effective Speed readout
        for checkbox in [tailwindCheckbox, paralysisCheckbox, trickRoomCheckbox] {
            checkbox.controlSize = .small
            checkbox.target = self
            checkbox.action = #selector(inputsChanged)
        }

        effectiveSpeedLabel.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        effectiveSpeedLabel.textColor = .controlAccentColor

        minBaseSpeedLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        minBaseSpeedLabel.textColor = .secondaryLabelColor

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let row3 = NSStackView(views: [
            tailwindCheckbox,
            paralysisCheckbox,
            trickRoomCheckbox,
            spacer,
            effectiveSpeedLabel,
            minBaseSpeedLabel,
        ])
        row3.orientation = .horizontal
        row3.alignment = .centerY
        row3.spacing = 12

        // Divider + Row 4: Opponent Benchmark
        let divider = NSBox()
        divider.boxType = .separator

        populateNaturePopUp(oppNaturePopUp, selected: .boosting)
        oppNaturePopUp.target = self
        oppNaturePopUp.action = #selector(inputsChanged)

        oppIVPopUp.controlSize = .small
        for iv in [31, 0] {
            oppIVPopUp.addItem(withTitle: "\(iv) IV")
            oppIVPopUp.lastItem?.tag = iv
        }
        oppIVPopUp.target = self
        oppIVPopUp.action = #selector(inputsChanged)

        oppEVPopUp.controlSize = .small
        for ev in [252, 0] {
            oppEVPopUp.addItem(withTitle: "\(ev) EV")
            oppEVPopUp.lastItem?.tag = ev
        }
        oppEVPopUp.target = self
        oppEVPopUp.action = #selector(inputsChanged)

        populateStagePopUp(oppStagePopUp, selected: 0)
        oppStagePopUp.target = self
        oppStagePopUp.action = #selector(inputsChanged)

        oppScarfCheckbox.controlSize = .small
        oppScarfCheckbox.target = self
        oppScarfCheckbox.action = #selector(inputsChanged)

        let row4 = NSStackView(views: [
            makeFieldLabel(String(localized: "Opponent Benchmark:")),
            oppNaturePopUp,
            oppIVPopUp,
            oppEVPopUp,
            makeFieldLabel(String(localized: "Stage", table: "Dex") + ":"),
            oppStagePopUp,
            oppScarfCheckbox,
        ])
        row4.orientation = .horizontal
        row4.alignment = .centerY
        row4.spacing = 8

        let stack = NSStackView(views: [row1, row2, row3, divider, row4])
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
                stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
                row3.widthAnchor.constraint(equalTo: stack.widthAnchor),
                divider.widthAnchor.constraint(equalTo: stack.widthAnchor),
            ])
        }
        return box
    }

    private func makeFieldLabel(_ text: String) -> NSTextField {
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
        step: Int,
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
        stepper.increment = Double(step)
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

    private func populateNaturePopUp(_ popUp: NSPopUpButton, selected: SpeedNatureModifier) {
        popUp.controlSize = .small
        popUp.removeAllItems()
        for mod in [SpeedNatureModifier.boosting, .neutral, .hindering] {
            popUp.addItem(withTitle: mod.title)
            popUp.lastItem?.tag = mod.rawValue
        }
        popUp.selectItem(withTag: selected.rawValue)
    }

    private func populateStagePopUp(_ popUp: NSPopUpButton, selected: Int) {
        popUp.controlSize = .small
        popUp.removeAllItems()
        for stage in stride(from: 6, through: -6, by: -1) {
            let label = stage > 0 ? "+\(stage)" : "\(stage)"
            popUp.addItem(withTitle: label)
            popUp.lastItem?.tag = stage
        }
        popUp.selectItem(withTag: selected)
    }

    // MARK: - Data Loading & Calculation

    private func loadData(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                async let names = PokeType.localizedNames(in: db, language: language)
                async let pokemon = SpeedPokemon.loadAll(in: db, language: language)
                let (loadedNames, loadedPokemon) = try await (names, pokemon)
                guard !Task.isCancelled else { return }

                self.typeNames = loadedNames
                self.allPokemon = loadedPokemon
                self.populatePokemonPopUp()
                self.recalculate()
            } catch {
                // Keep previous state on reload failure.
            }
        }
    }

    private func populatePokemonPopUp() {
        pokemonPopUp.removeAllItems()
        pokemonPopUp.addItem(withTitle: String(localized: "Custom Base Speed"))
        pokemonPopUp.lastItem?.tag = 0
        for mon in allPokemon {
            pokemonPopUp.addItem(withTitle: "#\(mon.dexNumber) \(mon.name) (\(mon.baseSpeed))")
            pokemonPopUp.lastItem?.tag = mon.id
        }
        if !pokemonPopUp.selectItem(withTag: selectedPokemonID) {
            pokemonPopUp.selectItem(at: 0)
            selectedPokemonID = 0
        }
    }

    private func readInputs() {
        targetBuild = SpeedBuild(
            baseSpeed: max(1, min(baseSpeedStepper.integerValue, 255)),
            level: max(1, min(levelStepper.integerValue, 100)),
            iv: max(0, min(ivStepper.integerValue, 31)),
            ev: max(0, min(evStepper.integerValue, 252)),
            nature: SpeedNatureModifier(rawValue: naturePopUp.selectedItem?.tag ?? 1) ?? .boosting,
            stage: stagePopUp.selectedItem?.tag ?? 0,
            item: SpeedItem(rawValue: itemPopUp.selectedItem?.tag ?? 0) ?? .none,
            ability: SpeedAbility(rawValue: abilityPopUp.selectedItem?.tag ?? 0) ?? .none,
            tailwind: tailwindCheckbox.state == .on,
            paralyzed: paralysisCheckbox.state == .on
        )
        trickRoom = trickRoomCheckbox.state == .on

        opponentTemplate = SpeedBuild(
            baseSpeed: 100,
            level: targetBuild.level,
            iv: oppIVPopUp.selectedItem?.tag ?? 31,
            ev: oppEVPopUp.selectedItem?.tag ?? 252,
            nature: SpeedNatureModifier(rawValue: oppNaturePopUp.selectedItem?.tag ?? 1) ?? .boosting,
            stage: oppStagePopUp.selectedItem?.tag ?? 0,
            item: oppScarfCheckbox.state == .on ? .choiceScarf : .none,
            ability: .none,
            tailwind: false,
            paralyzed: false
        )
    }

    private func recalculate() {
        readInputs()
        let effective = SpeedCalculatorEngine.effectiveSpeed(for: targetBuild)
        effectiveSpeedLabel.stringValue = "\(String(localized: "TargetSpd", table: "Dex")): \(effective)"

        if let minBase = SpeedCalculatorEngine.minimumBaseSpeed(toReach: effective, with: opponentTemplate) {
            minBaseSpeedLabel.stringValue = "\(String(localized: "Min Base Speed")): \(minBase)"
        } else {
            minBaseSpeedLabel.stringValue = "\(String(localized: "Min Base Speed")): >255"
        }

        let rows = SpeedCalculatorEngine.compare(
            targetSpeed: effective,
            pokemon: allPokemon,
            opponentTemplate: opponentTemplate,
            trickRoom: trickRoom
        )

        let firstCount = rows.count { $0.outcome == .movesFirst }
        let tieCount = rows.count { $0.outcome == .tie }
        let afterCount = rows.count { $0.outcome == .movesAfter }

        outcomeControl.setLabel("\(String(localized: "All")) (\(rows.count))", forSegment: 0)
        outcomeControl.setLabel("\(String(localized: "Moves First")) (\(firstCount))", forSegment: 1)
        outcomeControl.setLabel("\(String(localized: "Speed Tie")) (\(tieCount))", forSegment: 2)
        outcomeControl.setLabel("\(String(localized: "Moves After")) (\(afterCount))", forSegment: 3)

        table.setRows(rows)
        updateCounts()
    }

    private func applyTableFilter() {
        table.isIncluded = { [weak self] row in
            self?.matchesFilter(row) ?? true
        }
        updateCounts()
    }

    private func updateCounts() {
        listState.totalCount = table.sourceRows.count
        listState.shownCount = table.rows.count
    }

    private func matchesFilter(_ row: SpeedComparisonRow) -> Bool {
        switch selectedOutcomeFilter {
        case 1 where row.outcome != .movesFirst: return false
        case 2 where row.outcome != .tie: return false
        case 3 where row.outcome != .movesAfter: return false
        default: break
        }
        let query = listState.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return listState.matchesSearch(row.pokemon.name)
            || listState.matchesSearch(String(row.pokemon.dexNumber))
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        if let pending = pendingRestoredState {
            return try? JSONEncoder().encode(pending)
        }
        if isViewLoaded {
            readInputs()
        }
        let snapshot = RestorableState(
            selectedPokemonID: selectedPokemonID,
            baseSpeed: targetBuild.baseSpeed,
            level: targetBuild.level,
            iv: targetBuild.iv,
            ev: targetBuild.ev,
            natureRawValue: targetBuild.nature.rawValue,
            stage: targetBuild.stage,
            itemRawValue: targetBuild.item.rawValue,
            abilityRawValue: targetBuild.ability.rawValue,
            tailwind: targetBuild.tailwind,
            paralyzed: targetBuild.paralyzed,
            trickRoom: trickRoom,
            opponentNatureRawValue: opponentTemplate.nature.rawValue,
            opponentIV: opponentTemplate.iv,
            opponentEV: opponentTemplate.ev,
            opponentStage: opponentTemplate.stage,
            opponentChoiceScarf: opponentTemplate.item == .choiceScarf,
            outcomeFilter: selectedOutcomeFilter
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        selectedPokemonID = restored.selectedPokemonID
        selectedOutcomeFilter = (0..<4).contains(restored.outcomeFilter) ? restored.outcomeFilter : 0
        pendingRestoredState = restored
        if isViewLoaded {
            applyPendingRestoredStateIfNeeded()
            recalculate()
        }
    }

    private func applyPendingRestoredStateIfNeeded() {
        guard let restored = pendingRestoredState else { return }
        pendingRestoredState = nil

        let baseSpeed = max(1, min(restored.baseSpeed, 255))
        baseSpeedField.integerValue = baseSpeed
        baseSpeedStepper.integerValue = baseSpeed

        let level = max(1, min(restored.level, 100))
        levelField.integerValue = level
        levelStepper.integerValue = level

        let iv = max(0, min(restored.iv, 31))
        ivField.integerValue = iv
        ivStepper.integerValue = iv

        let ev = max(0, min(restored.ev, 252))
        evField.integerValue = ev
        evStepper.integerValue = ev

        naturePopUp.selectItem(withTag: restored.natureRawValue)
        stagePopUp.selectItem(withTag: restored.stage)
        itemPopUp.selectItem(withTag: restored.itemRawValue)
        abilityPopUp.selectItem(withTag: restored.abilityRawValue)
        tailwindCheckbox.state = restored.tailwind ? .on : .off
        paralysisCheckbox.state = restored.paralyzed ? .on : .off
        trickRoomCheckbox.state = restored.trickRoom ? .on : .off

        oppNaturePopUp.selectItem(withTag: restored.opponentNatureRawValue)
        oppIVPopUp.selectItem(withTag: restored.opponentIV)
        oppEVPopUp.selectItem(withTag: restored.opponentEV)
        oppStagePopUp.selectItem(withTag: restored.opponentStage)
        oppScarfCheckbox.state = restored.opponentChoiceScarf ? .on : .off

        outcomeControl.selectedSegment = selectedOutcomeFilter
        if !allPokemon.isEmpty {
            if !pokemonPopUp.selectItem(withTag: selectedPokemonID) {
                pokemonPopUp.selectItem(at: 0)
                selectedPokemonID = 0
            }
        }
    }

    // MARK: - Actions

    @objc private func pokemonPresetChanged() {
        let id = pokemonPopUp.selectedItem?.tag ?? 0
        selectedPokemonID = id
        if let mon = allPokemon.first(where: { $0.id == id }) {
            baseSpeedStepper.integerValue = mon.baseSpeed
            baseSpeedField.integerValue = mon.baseSpeed
            recalculate()
        }
        view.window?.invalidateRestorableState()
    }

    @objc private func stepperChanged(_ sender: NSStepper) {
        if sender === baseSpeedStepper {
            baseSpeedField.integerValue = sender.integerValue
            pokemonPopUp.selectItem(at: 0)
            selectedPokemonID = 0
        } else if sender === levelStepper {
            levelField.integerValue = sender.integerValue
        } else if sender === ivStepper {
            ivField.integerValue = sender.integerValue
        } else if sender === evStepper {
            evField.integerValue = sender.integerValue
        }
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func numericFieldChanged(_ sender: NSTextField) {
        if sender === baseSpeedField {
            let clamped = max(1, min(sender.integerValue, 255))
            sender.integerValue = clamped
            baseSpeedStepper.integerValue = clamped
            pokemonPopUp.selectItem(at: 0)
            selectedPokemonID = 0
        } else if sender === levelField {
            let clamped = max(1, min(sender.integerValue, 100))
            sender.integerValue = clamped
            levelStepper.integerValue = clamped
        } else if sender === ivField {
            let clamped = max(0, min(sender.integerValue, 31))
            sender.integerValue = clamped
            ivStepper.integerValue = clamped
        } else if sender === evField {
            let clamped = max(0, min(sender.integerValue, 252))
            sender.integerValue = clamped
            evStepper.integerValue = clamped
        }
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func inputsChanged() {
        recalculate()
        view.window?.invalidateRestorableState()
    }

    @objc private func outcomeFilterChanged() {
        selectedOutcomeFilter = outcomeControl.selectedSegment
        applyTableFilter()
        view.window?.invalidateRestorableState()
    }

    // MARK: - Table Columns

    private static func makeColumns(
        typeNamesProvider: @escaping @MainActor () -> [PokeType : String]
    ) -> [TableColumnSpec<SpeedComparisonRow>] {
        [
            .identifier("dex", width: 48, \.pokemon.dexNumber),
            .text("name", title: String(localized: "Pokemon", table: "Dex"), width: 200, isHideable: false, icon: \.pokemon.smallIconName, \.pokemon.name),
            TableColumnSpec(
                id: "types",
                title: String(localized: "TypeLabel", table: "Dex"),
                width: 124,
                minWidth: 100,
                cell: { row in
                    let names = typeNamesProvider()
                    let text: String = if let sec = row.pokemon.secondaryType {
                        "\(names[row.pokemon.primaryType] ?? row.pokemon.primaryType.englishName) / \(names[sec] ?? sec.englishName)"
                    } else {
                        names[row.pokemon.primaryType] ?? row.pokemon.primaryType.englishName
                    }
                    return .custom(text: text) { _ in
                        let view = TypeBadgePairView()
                        view.configure(primary: row.pokemon.primaryType, secondary: row.pokemon.secondaryType, names: names)
                        return view
                    }
                },
                areInIncreasingOrder: { $0.pokemon.primaryType.rawValue < $1.pokemon.primaryType.rawValue }
            ),
            .number("baseSpeed", title: String(localized: "BS_Short", table: "Dex"), width: 72, \.pokemon.baseSpeed),
            .number("opponentSpeed", title: String(localized: "SPD", table: "Dex"), width: 84, \.opponentSpeed),
            TableColumnSpec(
                id: "diff",
                title: String(localized: "Diff"),
                width: 72,
                minWidth: 54,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { row in
                    if row.difference == 0 { return .text("0") }
                    return .text(row.difference > 0 ? "+\(row.difference)" : "\(row.difference)")
                },
                areInIncreasingOrder: { $0.difference < $1.difference }
            ),
            TableColumnSpec(
                id: "outcome",
                title: String(localized: "Result", table: "Dex"),
                width: 110,
                minWidth: 80,
                alignment: .center,
                cell: { .text($0.outcome.title) },
                areInIncreasingOrder: { $0.outcome.rawValue < $1.outcome.rawValue },
                style: { row in
                    switch row.outcome {
                    case .movesFirst: movesFirstStyle
                    case .tie: tieStyle
                    case .movesAfter: movesAfterStyle
                    }
                }
            ),
        ]
    }
}
