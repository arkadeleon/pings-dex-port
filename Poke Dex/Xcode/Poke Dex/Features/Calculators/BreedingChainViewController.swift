//
//  BreedingChainViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Single-pane Breeding Chain Calculator (`Form_App_BreadChainCalculator`):
/// computes shortest Egg Move breeding chains for 1–4 selected Egg Moves in the active `GameVersion`.
@MainActor
final class BreedingChainViewController: NSViewController {
    private static let allMovesStyle = TableCellStyle(
        background: DexColor(214, 244, 224),
        textColor: DexColor(14, 108, 48),
        isBold: true
    )
    private static let directStyle = TableCellStyle(
        background: DexColor(232, 246, 236),
        textColor: DexColor(26, 124, 62),
        isBold: true
    )
    private static let twoStepStyle = TableCellStyle(
        background: DexColor(230, 242, 253),
        textColor: DexColor(28, 96, 174),
        isBold: false
    )
    private static let multiStepStyle = TableCellStyle(
        background: DexColor(254, 244, 222),
        textColor: DexColor(168, 102, 16),
        isBold: false
    )

    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let navigator: DexNavigator
    private let listState: ListState

    private let pokemonPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let eggGroupsLabel = NSTextField(labelWithString: "")
    private let maxStepsSegmented = NSSegmentedControl(labels: ["1", "2", "3"], trackingMode: .selectOne, target: nil, action: nil)
    private let movePopUps: [NSPopUpButton] = (0..<4).map { _ in NSPopUpButton(frame: .zero, pullsDown: false) }
    private let spinner = NSProgressIndicator()
    private let statusLabel = NSTextField(labelWithString: "")

    private let table: ListTable<BreedingChain>

    private var allPokemon: [BreedingPokemon] = []
    private var breedableTargets: [BreedingPokemon] = []
    private var availableEggMoves: [BreedingMoveOption] = []
    private struct RestorableState: Codable, Sendable {
        let selectedPokemonID: Int
        let maxSteps: Int
        let selectedMoveIDs: [Int?]
    }

    private var selectedPokemonID: Int = 183 // Marill (classic multi-move Egg Move example; falls back to first if missing)
    private var restoredMaxSteps: Int = 3
    private var selectedMoveIDs: [Int?] = [nil, nil, nil, nil]

    private var languageTask: Task<Void, Never>?
    private var versionTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var computeTask: Task<Void, Never>?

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

        self.table = ListTable<BreedingChain>(
            autosaveName: "BreedingChainResults",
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
        versionTask?.cancel()
        searchTask?.cancel()
        loadTask?.cancel()
        computeTask?.cancel()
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
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        table.bindLinks(to: navigator) { row, columnID in
            switch columnID {
            case "move": DexDestination(module: .move, entryID: row.moveID)
            case "father": DexDestination(module: .pokemon, entryID: row.initialFather.id)
            default: nil
            }
        }

        table.isIncluded = { [weak self] row in
            self?.matchesSearch(row) ?? true
        }

        reloadAll(language: settings.gameLanguage, version: PokeSettings.shared.gameVersion)

        languageTask = observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
            self?.reloadAll(language: language, version: PokeSettings.shared.gameVersion)
        }

        versionTask = observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
            guard let self else { return }
            self.reloadAll(language: self.settings.gameLanguage, version: version)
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

        // Row 1: Target Pokémon + Show in Pokédex + Egg Groups + Max Steps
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

        eggGroupsLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        eggGroupsLabel.textColor = .secondaryLabelColor

        maxStepsSegmented.controlSize = .small
        maxStepsSegmented.selectedSegment = max(0, min(restoredMaxSteps - 1, 2))
        maxStepsSegmented.target = self
        maxStepsSegmented.action = #selector(maxStepsChanged)

        let row1 = NSStackView(views: [
            makeSecondaryLabel(String(localized: "Pokemon", table: "Dex") + ":"),
            pokemonPopUp,
            openDexButton,
            eggGroupsLabel,
            makeSecondaryLabel(String(localized: "Max Steps:")),
            maxStepsSegmented,
        ])
        row1.orientation = .horizontal
        row1.alignment = .centerY
        row1.spacing = 8

        // Row 2: 1–4 Egg Move pickers + Reset
        var moveViews: [NSView] = [makeSecondaryLabel(String(localized: "Egg Moves:"))]
        for (index, popUp) in movePopUps.enumerated() {
            popUp.controlSize = .small
            popUp.tag = index
            popUp.target = self
            popUp.action = #selector(moveSelectionChanged(_:))
            popUp.widthAnchor.constraint(greaterThanOrEqualToConstant: 130).isActive = true
            moveViews.append(popUp)
        }

        let resetButton = NSButton(
            title: String(localized: "Reset", table: "Dex"),
            target: self,
            action: #selector(resetMoves)
        )
        resetButton.controlSize = .small
        resetButton.bezelStyle = .push
        moveViews.append(resetButton)

        let row2 = NSStackView(views: moveViews)
        row2.orientation = .horizontal
        row2.alignment = .centerY
        row2.spacing = 8

        // Row 3: Live status & spinner
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false

        statusLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        statusLabel.textColor = .secondaryLabelColor

        let row3 = NSStackView(views: [spinner, statusLabel])
        row3.orientation = .horizontal
        row3.alignment = .centerY
        row3.spacing = 6

        let stack = NSStackView(views: [row1, row2, row3])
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

    // MARK: - Data Loading & Background BFS

    private var selectedTarget: BreedingPokemon? {
        breedableTargets.first { $0.id == selectedPokemonID } ?? breedableTargets.first
    }

    private var maxDepth: Int {
        max(1, min(maxStepsSegmented.selectedSegment + 1, 3))
    }

    private func reloadAll(language: GameLanguage, version: GameVersion) {
        loadTask?.cancel()
        computeTask?.cancel()

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                async let pokemonTask = BreedingChainData.loadAllPokemon(in: db, language: language)
                async let eggIDsTask = BreedingChainData.loadPokemonIDsWithEggMoves(version: version, in: db)
                let (loadedPokemon, eggIDs) = try await (pokemonTask, eggIDsTask)
                guard !Task.isCancelled else { return }

                self.allPokemon = loadedPokemon
                self.breedableTargets = loadedPokemon.filter {
                    eggIDs.contains($0.id) && !$0.breedableEggGroups.isEmpty && !$0.isMega
                }
                self.populatePokemonPopUp()
                self.reloadEggMovesForSelectedTarget(language: language, version: version)
            } catch {
                self.statusLabel.stringValue = String(localized: "Can’t load breeding data.")
            }
        }
    }

    private func populatePokemonPopUp() {
        pokemonPopUp.removeAllItems()
        for mon in breedableTargets {
            pokemonPopUp.addItem(withTitle: "#\(mon.dexNumber) \(mon.name)")
            pokemonPopUp.lastItem?.tag = mon.id
        }
        if !pokemonPopUp.selectItem(withTag: selectedPokemonID) {
            pokemonPopUp.selectItem(at: 0)
            selectedPokemonID = pokemonPopUp.selectedItem?.tag ?? breedableTargets.first?.id ?? 1
        }
        updateEggGroupsReadout()
    }

    private func updateEggGroupsReadout() {
        guard let target = selectedTarget else {
            eggGroupsLabel.stringValue = ""
            return
        }
        eggGroupsLabel.stringValue = "\(String(localized: "EggGroup", table: "Dex")): \(target.eggGroupsSummary)"
    }

    private func reloadEggMovesForSelectedTarget(language: GameLanguage, version: GameVersion) {
        computeTask?.cancel()
        guard let target = selectedTarget else {
            availableEggMoves = []
            populateMovePopUps()
            table.setRows([])
            updateCounts()
            statusLabel.stringValue = String(localized: "No Pokémon with Egg Moves in this version.")
            return
        }

        let targetID = target.id
        computeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                let moves = try await BreedingChainData.loadEggMoves(
                    forPokemonID: targetID,
                    version: version,
                    in: db,
                    language: language
                )
                guard !Task.isCancelled else { return }

                self.availableEggMoves = moves
                let validIDs = Set(moves.map(\.moveID))
                for i in 0..<4 {
                    if let current = self.selectedMoveIDs[i], !validIDs.contains(current) {
                        self.selectedMoveIDs[i] = nil
                    }
                }
                if self.selectedMoveIDs.allSatisfy({ $0 == nil }), let first = moves.first {
                    self.selectedMoveIDs[0] = first.moveID
                }
                self.populateMovePopUps()
                self.runChainSearch(language: language, version: version)
            } catch {
                self.statusLabel.stringValue = String(localized: "Can’t load Egg Moves.")
            }
        }
    }

    private func populateMovePopUps() {
        for (index, popUp) in movePopUps.enumerated() {
            popUp.removeAllItems()
            popUp.addItem(withTitle: "—")
            popUp.lastItem?.tag = -1
            for move in availableEggMoves {
                popUp.addItem(withTitle: move.name)
                popUp.lastItem?.tag = move.moveID
            }
            if let selectedID = selectedMoveIDs[index], popUp.selectItem(withTag: selectedID) {
                continue
            }
            popUp.selectItem(at: 0)
            selectedMoveIDs[index] = nil
        }
    }

    private func selectedMoves() -> [BreedingMoveOption] {
        var seen = Set<Int>()
        var result: [BreedingMoveOption] = []
        for id in selectedMoveIDs {
            guard let id, seen.insert(id).inserted,
                  let option = availableEggMoves.first(where: { $0.moveID == id }) else { continue }
            result.append(option)
        }
        return result
    }

    private func runChainSearch(language: GameLanguage, version: GameVersion) {
        computeTask?.cancel()
        guard let target = selectedTarget else { return }
        let chosenMoves = selectedMoves()
        guard !chosenMoves.isEmpty else {
            spinner.stopAnimation(nil)
            table.setRows([])
            updateCounts()
            statusLabel.stringValue = String(localized: "Select at least one Egg Move.")
            return
        }

        let snapshotPokemon = allPokemon
        let depth = maxDepth
        spinner.startAnimation(nil)
        statusLabel.stringValue = String(localized: "Searching breeding chains…")

        computeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let db = try database.get()
                let learners = try await BreedingChainData.loadLearners(
                    forMoveIDs: chosenMoves.map(\.moveID),
                    version: version,
                    in: db,
                    language: language
                )
                guard !Task.isCancelled else { return }

                let chains = await Task.detached(priority: .userInitiated) {
                    BreedingChainEngine.findChains(
                        target: target,
                        selectedMoves: chosenMoves,
                        allPokemon: snapshotPokemon,
                        learnersByMove: learners,
                        maxDepth: depth
                    )
                }.value

                guard !Task.isCancelled else { return }
                self.spinner.stopAnimation(nil)
                self.table.setRows(chains)
                self.updateCounts()

                if chains.isEmpty {
                    self.statusLabel.stringValue = String(localized: "No breeding chains found within \(depth) steps.")
                } else {
                    self.statusLabel.stringValue = String(localized: "Found \(chains.count) chains in \(version.title).")
                }
            } catch {
                self.spinner.stopAnimation(nil)
                self.statusLabel.stringValue = String(localized: "Can’t compute breeding chains.")
            }
        }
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

    private func matchesSearch(_ row: BreedingChain) -> Bool {
        let query = listState.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return listState.matchesSearch(row.moveName)
            || listState.matchesSearch(row.initialFather.name)
            || listState.matchesSearch(row.initialLearnMethod)
            || listState.matchesSearch(row.chainDescription)
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        let snapshot = RestorableState(
            selectedPokemonID: selectedPokemonID,
            maxSteps: isViewLoaded ? maxDepth : restoredMaxSteps,
            selectedMoveIDs: selectedMoveIDs
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        selectedPokemonID = restored.selectedPokemonID
        restoredMaxSteps = max(1, min(restored.maxSteps, 3))
        var moves: [Int?] = [nil, nil, nil, nil]
        for index in 0..<min(4, restored.selectedMoveIDs.count) {
            moves[index] = restored.selectedMoveIDs[index]
        }
        selectedMoveIDs = moves
        guard isViewLoaded else { return }
        maxStepsSegmented.selectedSegment = restoredMaxSteps - 1
        if !breedableTargets.isEmpty {
            populatePokemonPopUp()
            reloadEggMovesForSelectedTarget(language: settings.gameLanguage, version: PokeSettings.shared.gameVersion)
        }
    }

    // MARK: - Actions

    @objc private func pokemonChanged() {
        selectedPokemonID = pokemonPopUp.selectedItem?.tag ?? selectedPokemonID
        selectedMoveIDs = [nil, nil, nil, nil]
        updateEggGroupsReadout()
        reloadEggMovesForSelectedTarget(language: settings.gameLanguage, version: PokeSettings.shared.gameVersion)
        view.window?.invalidateRestorableState()
    }

    @objc private func openSelectedPokemon() {
        navigator.go(to: DexDestination(module: .pokemon, entryID: selectedPokemonID))
    }

    @objc private func moveSelectionChanged(_ sender: NSPopUpButton) {
        let slot = sender.tag
        guard selectedMoveIDs.indices.contains(slot) else { return }
        let tag = sender.selectedItem?.tag ?? -1
        selectedMoveIDs[slot] = tag > 0 ? tag : nil
        runChainSearch(language: settings.gameLanguage, version: PokeSettings.shared.gameVersion)
        view.window?.invalidateRestorableState()
    }

    @objc private func maxStepsChanged() {
        restoredMaxSteps = maxDepth
        runChainSearch(language: settings.gameLanguage, version: PokeSettings.shared.gameVersion)
        view.window?.invalidateRestorableState()
    }

    @objc private func resetMoves() {
        selectedMoveIDs = [availableEggMoves.first?.moveID, nil, nil, nil]
        populateMovePopUps()
        runChainSearch(language: settings.gameLanguage, version: PokeSettings.shared.gameVersion)
        view.window?.invalidateRestorableState()
    }

    // MARK: - Table Columns

    private static func makeColumns() -> [TableColumnSpec<BreedingChain>] {
        [
            TableColumnSpec(
                id: "move",
                title: String(localized: "Move", table: "Dex"),
                width: 155,
                minWidth: 110,
                isHideable: false,
                cell: { .text($0.moveName) },
                areInIncreasingOrder: { $0.moveName.localizedStandardCompare($1.moveName) == .orderedAscending },
                style: { $0.isCombinedAllMoves ? allMovesStyle : nil }
            ),
            TableColumnSpec(
                id: "steps",
                title: String(localized: "Steps"),
                width: 92,
                minWidth: 72,
                alignment: .center,
                cell: { row in
                    if row.isCombinedAllMoves {
                        return .text(String(localized: "All Moves"))
                    }
                    if row.hopCount == 1 {
                        return .text(String(localized: "Direct"))
                    }
                    return .text(String(localized: "\(row.hopCount) Steps"))
                },
                areInIncreasingOrder: { lhs, rhs in
                    let lRank = lhs.isCombinedAllMoves ? 0 : lhs.hopCount
                    let rRank = rhs.isCombinedAllMoves ? 0 : rhs.hopCount
                    return lRank < rRank
                },
                style: { row in
                    if row.isCombinedAllMoves { return allMovesStyle }
                    if row.hopCount == 1 { return directStyle }
                    if row.hopCount == 2 { return twoStepStyle }
                    return multiStepStyle
                }
            ),
            .text(
                "father",
                title: String(localized: "Initial Parent"),
                width: 170,
                icon: \.initialFather.smallIconName,
                \.initialFather.name
            ),
            .text(
                "method",
                title: String(localized: "Learn Method"),
                width: 108,
                \.initialLearnMethod
            ),
            .text(
                "chain",
                title: String(localized: "Breeding Chain"),
                width: 400,
                \.chainDescription
            ),
        ]
    }
}
