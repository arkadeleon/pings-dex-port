//
//  PokemonDetailViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Detail pane for a selected Pokémon: artwork header, base stats & EV yield, profile/training
/// attributes, defensive type matchups, evolution chain, and Pokédex descriptions.
@MainActor
final class PokemonDetailViewController: NSViewController {
    private struct LoadRequest: Equatable, Sendable {
        let pokemonID: Int?
        let language: GameLanguage
    }

    private struct LearnsetRequest: Equatable, Sendable {
        let pokemonID: Int?
        let version: GameVersion
        let language: GameLanguage
    }

    private let navigator: DexNavigator
    private let settings: DexSettings
    private let database: Result<Database, DatabaseError>

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))

    // Header
    private let artworkView = NSImageView()
    private let dexBadge = BadgeView(text: "")
    private let generationBadge = BadgeView(text: "")
    private let shapeView = NSImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let speciesField = NSTextField(labelWithString: "")
    private let typePairView = TypeBadgePairView()

    // Base stats & EV yield
    private let baseStatBarsView = BaseStatBarsView()
    private let evYieldField = NSTextField(wrappingLabelWithString: "")

    // Profile & training stats
    private let profileStatsView = StatsGridView()

    // Defensive type matchups
    private let matchupsView = PokemonTypeMatchupsView()

    // Evolution chain
    private let selectionGroup = DetailSelectionGroup()
    private lazy var evolutionTable = DetailTable(
        title: String(localized: "Evolution", table: "Dex"),
        autosaveName: "PokemonDetailEvolutions",
        columns: [
            .name("From", title: String(localized: "EvoPre", table: "Dex"), width: 150),
            .text("Method", title: String(localized: "EvoType", table: "Dex"), width: 170),
            .text("Condition", title: String(localized: "Condition", table: "Dex"), width: 110),
            .name("To", title: String(localized: "EvoPost", table: "Dex"), width: 150),
        ],
        navigator: navigator,
        selectionGroup: selectionGroup
    )
    private lazy var evolutionSection = DetailSectionView(
        title: String(localized: "Evolution", table: "Dex"),
        content: evolutionTable.view
    )

    // Learnset (lazy per Pokémon + GameVersion)
    private lazy var learnsetFilterControl: NSSegmentedControl = {
        let control = NSSegmentedControl(
            labels: LearnMethodCategory.allCases.map(\.title),
            trackingMode: .selectOne,
            target: self,
            action: #selector(learnsetCategoryChanged)
        )
        control.selectedSegment = 0
        control.controlSize = .small
        return control
    }()
    private lazy var learnsetTable = DetailTable(
        title: String(localized: "Learnset", table: "Dex"),
        autosaveName: "PokemonDetailLearnset",
        columns: [
            .text("Method", title: String(localized: "Level", table: "Dex"), width: 78),
            .name("Move", title: String(localized: "Move", table: "Dex"), width: 150),
            .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 72),
            .text("Category", title: String(localized: "Category", table: "Dex"), width: 78),
            .number("Power", title: String(localized: "Power", table: "Dex"), width: 46),
            .number("Accuracy", title: String(localized: "Accuracy", table: "Dex"), width: 48),
            .number("PP", title: String(localized: "PP", table: "Dex"), width: 40),
        ],
        navigator: navigator,
        selectionGroup: selectionGroup
    )
    private lazy var learnsetContentStack: NSStackView = {
        let stack = NSStackView(views: [learnsetFilterControl, learnsetTable.view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        NSLayoutConstraint.activate([
            learnsetTable.view.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        return stack
    }()
    private lazy var learnsetSection = DetailSectionView(
        title: String(localized: "Learnset", table: "Dex"),
        content: learnsetContentStack
    )

    // Pokédex descriptions
    private let descriptionsGrid = StatsGridView()
    private lazy var descriptionsSection = DetailSectionView(
        title: String(localized: "Description", table: "Dex"),
        content: descriptionsGrid
    )

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var learnsetTask: Task<Void, Never>?
    private var shownRequest: LoadRequest?
    private var shownLearnsetRequest: LearnsetRequest?
    private var currentDetail: PokemonDetail?
    private var currentLearnset: [PokemonLearnsetEntry] = []

    init(
        navigator: DexNavigator,
        settings: DexSettings? = nil,
        database: Result<Database, DatabaseError> = PokeDatabase.shared
    ) {
        self.navigator = navigator
        self.settings = settings ?? .shared
        self.database = database
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = NSView()
        for subview in [stackView, emptyState] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(subview)
            NSLayoutConstraint.activate([
                subview.topAnchor.constraint(equalTo: root.topAnchor),
                subview.bottomAnchor.constraint(equalTo: root.bottomAnchor),
                subview.leadingAnchor.constraint(equalTo: root.leadingAnchor),
                subview.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            ])
        }
        stackView.isHidden = true
        view = root

        stackView.addArrangedSubview(makeHeader())
        stackView.addArrangedSubview(makeStatsSection())
        stackView.addArrangedSubview(DetailSectionView(
            title: String(localized: "Information", table: "Dex"),
            content: profileStatsView
        ))
        stackView.addArrangedSubview(DetailSectionView(
            title: String(localized: "TypeEff", table: "Dex"),
            content: matchupsView
        ))
        stackView.addArrangedSubview(evolutionSection)
        stackView.addArrangedSubview(learnsetSection)
        stackView.addArrangedSubview(descriptionsSection)
    }

    private func makeHeader() -> NSView {
        artworkView.imageScaling = .scaleProportionallyUpOrDown
        artworkView.imageAlignment = .alignCenter
        artworkView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            artworkView.widthAnchor.constraint(equalToConstant: 120),
            artworkView.heightAnchor.constraint(equalToConstant: 120),
        ])

        nameField.font = .preferredFont(forTextStyle: .title1)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        speciesField.font = .preferredFont(forTextStyle: .subheadline)
        speciesField.textColor = .secondaryLabelColor
        speciesField.isSelectable = true

        shapeView.imageScaling = .scaleProportionallyUpOrDown
        shapeView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            shapeView.widthAnchor.constraint(equalToConstant: 20),
            shapeView.heightAnchor.constraint(equalToConstant: 20),
        ])

        let badgesRow = NSStackView(views: [dexBadge, generationBadge, shapeView])
        badgesRow.orientation = .horizontal
        badgesRow.alignment = .centerY
        badgesRow.spacing = 6

        let textColumn = NSStackView(views: [badgesRow, nameField, speciesField, typePairView])
        textColumn.orientation = .vertical
        textColumn.alignment = .leading
        textColumn.spacing = 6

        let header = NSStackView(views: [artworkView, textColumn])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 16
        return header
    }

    private func makeStatsSection() -> NSView {
        evYieldField.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        evYieldField.textColor = .secondaryLabelColor
        evYieldField.isSelectable = true

        let container = NSStackView(views: [baseStatBarsView, evYieldField])
        container.orientation = .vertical
        container.alignment = .leading
        container.spacing = 8
        NSLayoutConstraint.activate([
            baseStatBarsView.widthAnchor.constraint(equalTo: container.widthAnchor),
        ])

        return DetailSectionView(
            title: String(localized: "BS", table: "Dex"),
            content: container
        )
    }

    private struct ObservationKey: Equatable, Sendable {
        let destination: DexDestination
        let language: GameLanguage
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                ObservationKey(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] key in
                guard let self, key.destination.moduleID == PokeModule.pokemon.moduleID else { return }
                load(LoadRequest(pokemonID: key.destination.entryID, language: key.language))
                loadLearnset(LearnsetRequest(
                    pokemonID: key.destination.entryID,
                    version: PokeSettings.shared.gameVersion,
                    language: key.language
                ))
            },
            observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
                guard let self else { return }
                refreshDescriptions()
                if navigator.destination.moduleID == PokeModule.pokemon.moduleID {
                    loadLearnset(LearnsetRequest(
                        pokemonID: navigator.destination.entryID,
                        version: version,
                        language: settings.gameLanguage
                    ))
                }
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
        updateSectionVisibility()
    }

    // MARK: - Loading

    private func load(_ request: LoadRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let pokemonID = request.pokemonID else {
            shownRequest = request
            currentDetail = nil
            showEmpty(error: nil)
            return
        }

        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let db = try databaseResult.get()
                let detail = try await PokemonDetail.load(id: pokemonID, in: db, language: request.language)
                guard let self, !Task.isCancelled else { return }
                let isSameEntry = shownRequest?.pokemonID == pokemonID
                shownRequest = request
                currentDetail = detail
                if let detail {
                    render(detail, keepsScrollPosition: isSameEntry)
                } else {
                    showEmpty(error: nil)
                }
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                currentDetail = nil
                showEmpty(error: error)
            }
        }
    }

    private func showEmpty(error: (any Error)?) {
        stackView.isHidden = true
        emptyState.isHidden = false
        emptyState.title = error == nil
            ? String(localized: "No Selection")
            : String(localized: "Can’t Load Pokémon")
        emptyState.message = error?.localizedDescription ?? ""
    }

    // MARK: - Rendering

    private func render(_ detail: PokemonDetail, keepsScrollPosition: Bool) {
        artworkView.image = NSImage(named: detail.artworkName)
        artworkView.setAccessibilityLabel(detail.displayName)
        dexBadge.text = String(format: "#%03d", detail.nationalDexNumber)
        generationBadge.text = detail.generationTitle

        if let shapeName = detail.shapeIconName, let shapeImage = NSImage(named: shapeName) {
            shapeView.image = shapeImage
            shapeView.isHidden = false
            let shapeTitle = String(localized: "Shape", table: "Dex")
            shapeView.toolTip = shapeTitle
            shapeView.setAccessibilityLabel(shapeTitle)
        } else {
            shapeView.image = nil
            shapeView.isHidden = true
            shapeView.setAccessibilityLabel(nil)
        }

        nameField.stringValue = detail.displayName
        speciesField.stringValue = detail.species
        speciesField.isHidden = detail.species.isEmpty

        var headerTypeNames: [PokeType: String] = [detail.type1: detail.type1Name]
        if let t2 = detail.type2, let t2Name = detail.type2Name {
            headerTypeNames[t2] = t2Name
        }
        typePairView.configure(primary: detail.type1, secondary: detail.type2, names: headerTypeNames)

        // Base Stats + EV Yield
        baseStatBarsView.configure(stats: detail.baseStats)
        let evLabel = String(localized: "EV", table: "Dex")
        if detail.evYield.summaryParts.isEmpty {
            evYieldField.stringValue = "\(evLabel): –"
        } else {
            let parts = detail.evYield.summaryParts.map { "\($0.value) \($0.stat.title)" }.joined(separator: ", ")
            evYieldField.stringValue = "\(evLabel): \(parts)"
        }

        // Profile & Training
        var profileRows: [(label: String, value: NSView)] = []
        if !detail.abilities.isEmpty {
            let abilitiesStack = NSStackView(views: detail.abilities.map { makeAbilityButton($0) })
            abilitiesStack.orientation = .horizontal
            abilitiesStack.alignment = .centerY
            abilitiesStack.spacing = 10
            profileRows.append((String(localized: "Ability", table: "Dex"), abilitiesStack))
        }
        if !detail.eggGroups.isEmpty {
            profileRows.append((
                String(localized: "EggGroup", table: "Dex"),
                StatsGridView.valueField(detail.eggGroups.joined(separator: " / "))
            ))
        }
        profileRows.append((String(localized: "GenderRatio", table: "Dex"), StatsGridView.valueField(detail.genderRatio)))
        profileRows.append((String(localized: "CatchRate", table: "Dex"), StatsGridView.valueField("\(detail.catchRate)")))
        profileRows.append((String(localized: "BaseTameness", table: "Dex"), StatsGridView.valueField("\(detail.baseTameness)")))
        let steps = detail.hatchCycles * 255
        profileRows.append((
            String(localized: "HatchCycle", table: "Dex"),
            StatsGridView.valueField("\(detail.hatchCycles) (\(steps.formatted()))")
        ))
        profileRows.append((String(localized: "Exp", table: "Dex"), StatsGridView.valueField(detail.baseExp.formatted())))
        profileRows.append((String(localized: "Exp100", table: "Dex"), StatsGridView.valueField(detail.expAt100.formatted())))
        profileRows.append((String(localized: "Height", table: "Dex"), StatsGridView.valueField(detail.formattedHeight)))
        profileRows.append((String(localized: "Weight", table: "Dex"), StatsGridView.valueField(detail.formattedWeight)))
        profileRows.append((String(localized: "Color", table: "Dex"), StatsGridView.valueField(detail.color)))
        profileRows.append((String(localized: "EvoStage", table: "Dex"), StatsGridView.valueField(detail.evoStage)))
        profileStatsView.setRows(views: profileRows)

        // Type Matchups
        matchupsView.configure(
            normal: detail.normalMatchups,
            inverse: detail.inverseMatchups,
            abilityMatchups: detail.abilityMatchups,
            typeNames: detail.typeNames
        )

        // Evolution Chain
        let evoRows: [DetailRow] = detail.evolutions.enumerated().map { index, step in
            var links: [Int: DexDestination] = [
                0: DexDestination(module: .pokemon, entryID: step.fromID),
                3: DexDestination(module: .pokemon, entryID: step.toID),
            ]
            if let conditionLink = step.conditionLink {
                links[2] = conditionLink
            }
            return DetailRow(
                index: index,
                values: [
                    .icon(step.fromIconName, step.fromDisplayName),
                    .text(step.method),
                    .text(step.condition ?? "–"),
                    .icon(step.toIconName, step.toDisplayName),
                ],
                links: links
            )
        }
        evolutionTable.setRows(evoRows, keepsSelection: keepsScrollPosition)

        // Pokédex Descriptions
        refreshDescriptions()

        updateSectionVisibility()
        stackView.isHidden = false
        emptyState.isHidden = true
        view.needsLayout = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    private func refreshDescriptions() {
        guard let detail = currentDetail else { return }
        let activeVersionID = PokeSettings.shared.gameVersion.rawValue
        let activePair: Set<Int> = [activeVersionID, activeVersionID + 1]

        let rows: [(label: String, value: NSView)] = detail.descriptions.map { entry in
            let field = NSTextField(wrappingLabelWithString: entry.text)
            field.isSelectable = true
            let isActive = activePair.contains(entry.gameID)
            field.font = isActive
                ? .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
                : .systemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            field.textColor = isActive ? .labelColor : .secondaryLabelColor
            return (entry.gameName, field)
        }
        descriptionsGrid.setRows(views: rows)
    }

    private func loadLearnset(_ request: LearnsetRequest) {
        guard request != shownLearnsetRequest else { return }
        learnsetTask?.cancel()
        guard let pokemonID = request.pokemonID else {
            shownLearnsetRequest = request
            currentLearnset = []
            learnsetTable.setRows([])
            updateSectionVisibility()
            return
        }

        let databaseResult = database
        learnsetTask = Task { [weak self] in
            do {
                let db = try databaseResult.get()
                let entries = try await PokemonLearnsetEntry.load(
                    pokemonID: pokemonID,
                    version: request.version,
                    in: db,
                    language: request.language
                )
                guard let self, !Task.isCancelled else { return }
                let keepsSelection = shownLearnsetRequest?.pokemonID == pokemonID
                shownLearnsetRequest = request
                currentLearnset = entries
                applyLearnsetFilter(keepsSelection: keepsSelection)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownLearnsetRequest = request
                currentLearnset = []
                learnsetTable.setRows([])
                updateSectionVisibility()
            }
        }
    }

    @objc private func learnsetCategoryChanged() {
        applyLearnsetFilter(keepsSelection: false)
    }

    private func applyLearnsetFilter(keepsSelection: Bool) {
        let selectedCategory = LearnMethodCategory(rawValue: learnsetFilterControl.selectedSegment) ?? .all
        let filtered = selectedCategory == .all
            ? currentLearnset
            : currentLearnset.filter { $0.methodCategory == selectedCategory }

        let rows: [DetailRow] = filtered.enumerated().map { index, entry in
            DetailRow(
                index: index,
                values: [
                    .text(entry.methodText),
                    .text(entry.moveName),
                    .text(entry.typeName),
                    entry.categoryIconName.map { .icon($0, entry.categoryName) } ?? .text(entry.categoryName),
                    .dashedNumber(entry.power),
                    .dashedNumber(entry.accuracy),
                    .dashedNumber(entry.pp),
                ],
                links: [1: DexDestination(module: .move, entryID: entry.moveID)],
                styles: [
                    2: TableCellStyle(background: entry.type.dexColor, textColor: entry.type.dexForegroundColor, isBold: true),
                ]
            )
        }
        learnsetTable.setRows(rows, keepsSelection: keepsSelection)
        updateSectionVisibility()
    }

    private func updateSectionVisibility() {
        let hidesEmpty = settings.hidesEmptySections
        evolutionSection.isHidden = hidesEmpty && evolutionTable.isEmpty
        learnsetSection.isHidden = hidesEmpty && currentLearnset.isEmpty
        descriptionsSection.isHidden = hidesEmpty && (currentDetail?.descriptions.isEmpty ?? true)
    }

    private func makeAbilityButton(_ ability: PokemonDetail.AbilitySlot) -> NSButton {
        let title = ability.isHidden
            ? "\(ability.name) (\(String(localized: "Hidden")))"
            : ability.name
        let button = NSButton(title: title, target: self, action: #selector(abilityClicked(_:)))
        button.isBordered = false
        button.contentTintColor = .linkColor
        button.tag = ability.id
        return button
    }

    @objc private func abilityClicked(_ sender: NSButton) {
        navigator.go(to: DexDestination(module: .ability, entryID: sender.tag))
    }
}
