//
//  MoveDetailViewController.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Detail pane for a selected Move: header badges, stats & targeting diagram, description,
/// Gen 1–7 TM/HM numbers, and version-filtered Pokémon learners (`DB_PM_MV<version>`).
@MainActor
final class MoveDetailViewController: NSViewController {
    private struct MoveRequest: Equatable, Sendable {
        let moveID: Int?
        let language: GameLanguage
    }

    private struct LearnersRequest: Equatable, Sendable {
        let moveID: Int?
        let version: GameVersion
        let language: GameLanguage
    }

    private struct ObservationKey: Equatable, Sendable {
        let destination: DexDestination
        let language: GameLanguage
    }

    private let navigator: DexNavigator
    private let settings: DexSettings
    private let database: Result<Database, DatabaseError>

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))

    // Header
    private let idBadge = BadgeView(text: "")
    private let generationBadge = BadgeView(text: "")
    private let nameField = NSTextField(labelWithString: "")
    private let typeBadgeView = TypeBadgeView()
    private let categoryIconView = NSImageView()
    private let categoryField = NSTextField(labelWithString: "")

    // Stats & Description
    private let statsView = StatsGridView()
    private let descriptionField = NSTextField(wrappingLabelWithString: "")
    private lazy var descriptionSection = DetailSectionView(
        title: String(localized: "Description", table: "Dex"),
        content: descriptionField
    )

    // Learners
    private let selectionGroup = DetailSelectionGroup()
    private lazy var learnerFilterControl: NSSegmentedControl = {
        let control = NSSegmentedControl(
            labels: LearnMethodCategory.allCases.map(\.title),
            trackingMode: .selectOne,
            target: self,
            action: #selector(learnerCategoryChanged)
        )
        control.selectedSegment = 0
        control.controlSize = .small
        return control
    }()
    private lazy var learnersTable = DetailTable(
        title: String(localized: "Learned By"),
        autosaveName: "MoveDetailLearners",
        columns: [
            .text("Method", title: String(localized: "Level", table: "Dex"), width: 78),
            .name("Pokemon", title: String(localized: "Pokemon", table: "Dex"), width: 180),
            .text("Type1", title: String(localized: "TypeLabel", table: "Dex"), width: 72),
            .text("Type2", title: "", width: 72),
        ],
        navigator: navigator,
        selectionGroup: selectionGroup
    )
    private lazy var learnersContentStack: NSStackView = {
        let stack = NSStackView(views: [learnerFilterControl, learnersTable.view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        NSLayoutConstraint.activate([
            learnersTable.view.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        return stack
    }()
    private lazy var learnersSection = DetailSectionView(
        title: String(localized: "Learned By"),
        content: learnersContentStack
    )

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var learnersTask: Task<Void, Never>?
    private var shownMoveRequest: MoveRequest?
    private var shownLearnersRequest: LearnersRequest?
    private var currentMove: Move?
    private var currentLearners: [MoveLearner] = []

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

        descriptionField.isSelectable = true
        descriptionField.font = .systemFont(ofSize: NSFont.systemFontSize)

        stackView.addArrangedSubview(makeHeader())
        stackView.addArrangedSubview(DetailSectionView(
            title: String(localized: "Information", table: "Dex"),
            content: statsView
        ))
        stackView.addArrangedSubview(descriptionSection)
        stackView.addArrangedSubview(learnersSection)
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title1)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        categoryIconView.imageScaling = .scaleProportionallyUpOrDown
        categoryIconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            categoryIconView.widthAnchor.constraint(equalToConstant: 24),
            categoryIconView.heightAnchor.constraint(equalToConstant: 14),
        ])

        categoryField.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
        categoryField.textColor = .secondaryLabelColor

        let badgesRow = NSStackView(views: [idBadge, generationBadge])
        badgesRow.orientation = .horizontal
        badgesRow.alignment = .centerY
        badgesRow.spacing = 6

        let metaRow = NSStackView(views: [typeBadgeView, categoryIconView, categoryField])
        metaRow.orientation = .horizontal
        metaRow.alignment = .centerY
        metaRow.spacing = 8

        let header = NSStackView(views: [badgesRow, nameField, metaRow])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 6
        return header
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                ObservationKey(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] key in
                guard let self, key.destination.moduleID == PokeModule.move.moduleID else { return }
                loadMove(MoveRequest(moveID: key.destination.entryID, language: key.language))
                loadLearners(LearnersRequest(
                    moveID: key.destination.entryID,
                    version: PokeSettings.shared.gameVersion,
                    language: key.language
                ))
            },
            observeChanges({ PokeSettings.shared.gameVersion }) { [weak self] version in
                guard let self, navigator.destination.moduleID == PokeModule.move.moduleID else { return }
                loadLearners(LearnersRequest(
                    moveID: navigator.destination.entryID,
                    version: version,
                    language: settings.gameLanguage
                ))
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

    private func loadMove(_ request: MoveRequest) {
        guard request != shownMoveRequest else { return }
        loadTask?.cancel()
        guard let moveID = request.moveID else {
            shownMoveRequest = request
            currentMove = nil
            showEmpty(error: nil)
            return
        }

        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let db = try databaseResult.get()
                let move = try await Move.load(id: moveID, in: db, language: request.language)
                guard let self, !Task.isCancelled else { return }
                let isSameEntry = shownMoveRequest?.moveID == moveID
                shownMoveRequest = request
                currentMove = move
                if let move {
                    render(move, keepsScrollPosition: isSameEntry)
                } else {
                    showEmpty(error: nil)
                }
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownMoveRequest = request
                currentMove = nil
                showEmpty(error: error)
            }
        }
    }

    private func loadLearners(_ request: LearnersRequest) {
        guard request != shownLearnersRequest else { return }
        learnersTask?.cancel()
        guard let moveID = request.moveID else {
            shownLearnersRequest = request
            currentLearners = []
            learnersTable.setRows([])
            updateSectionVisibility()
            return
        }

        let databaseResult = database
        learnersTask = Task { [weak self] in
            do {
                let db = try databaseResult.get()
                let learners = try await MoveLearner.load(
                    moveID: moveID,
                    version: request.version,
                    in: db,
                    language: request.language
                )
                guard let self, !Task.isCancelled else { return }
                let keepsSelection = shownLearnersRequest?.moveID == moveID
                shownLearnersRequest = request
                currentLearners = learners
                applyLearnerFilter(keepsSelection: keepsSelection)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownLearnersRequest = request
                currentLearners = []
                learnersTable.setRows([])
                updateSectionVisibility()
            }
        }
    }

    private func showEmpty(error: (any Error)?) {
        stackView.isHidden = true
        emptyState.isHidden = false
        emptyState.title = error == nil
            ? String(localized: "No Selection")
            : String(localized: "Can’t Load Moves")
        emptyState.message = error?.localizedDescription ?? ""
    }

    // MARK: - Rendering

    private func render(_ move: Move, keepsScrollPosition: Bool) {
        idBadge.text = String(format: "#%03d", move.id)
        generationBadge.text = move.generationTitle
        nameField.stringValue = move.name
        typeBadgeView.configure(type: move.type, name: move.typeName)
        categoryIconView.image = NSImage(named: move.category.iconName)
        categoryIconView.setAccessibilityLabel(move.categoryName)
        categoryField.stringValue = move.categoryName

        var rows: [(label: String, value: NSView)] = [
            (String(localized: "Power", table: "Dex"), StatsGridView.valueField(move.power > 0 ? "\(move.power)" : "–")),
            (String(localized: "Accuracy", table: "Dex"), StatsGridView.valueField(move.accuracy > 0 ? "\(move.accuracy)%" : "–")),
            (String(localized: "PP", table: "Dex"), StatsGridView.valueField(move.pp > 0 ? "\(move.pp)" : "–")),
            (String(localized: "Priority", table: "Dex"), StatsGridView.valueField(NumberText.signedOrDash(move.priority))),
        ]

        let rangeView = makeRangeView(move.rangeID)
        rows.append((String(localized: "Range", table: "Dex"), rangeView))

        let tmhmEntries = move.tmhmByGeneration
        if !tmhmEntries.isEmpty {
            let text = tmhmEntries.map { entry in
                let genTitle = Bundle.main.localizedString(forKey: "Gen\(entry.generation)", value: nil, table: "Dex")
                return "\(genTitle): \(entry.label)"
            }.joined(separator: "  ·  ")
            let field = NSTextField(wrappingLabelWithString: text)
            field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            field.isSelectable = true
            rows.append((String(localized: "TMHM", table: "Dex"), field))
        }

        statsView.setRows(views: rows)

        descriptionField.stringValue = move.description
        updateSectionVisibility()

        stackView.isHidden = false
        emptyState.isHidden = true
        view.needsLayout = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    private func makeRangeView(_ rangeID: Int) -> NSView {
        let imageView = NSImageView()
        imageView.image = NSImage(named: "MV_Range_\(rangeID)")
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.setAccessibilityLabel("\(String(localized: "Range", table: "Dex")) #\(rangeID)")
        imageView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 48),
            imageView.heightAnchor.constraint(equalToConstant: 24),
        ])
        let label = StatsGridView.valueField("#\(rangeID)")
        let stack = NSStackView(views: [imageView, label])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        return stack
    }

    @objc private func learnerCategoryChanged() {
        applyLearnerFilter(keepsSelection: false)
    }

    private func applyLearnerFilter(keepsSelection: Bool) {
        let selectedCategory = LearnMethodCategory(rawValue: learnerFilterControl.selectedSegment) ?? .all
        let filtered = selectedCategory == .all
            ? currentLearners
            : currentLearners.filter { $0.methodCategory == selectedCategory }

        let rows: [DetailRow] = filtered.enumerated().map { index, learner in
            var styles: [Int: TableCellStyle] = [
                2: TableCellStyle(background: learner.type1.dexColor, textColor: learner.type1.dexForegroundColor, isBold: true),
            ]
            if let type2 = learner.type2 {
                styles[3] = TableCellStyle(background: type2.dexColor, textColor: type2.dexForegroundColor, isBold: true)
            }
            return DetailRow(
                index: index,
                values: [
                    .text(learner.methodText),
                    .icon(learner.iconName, learner.displayName),
                    .text(learner.type1Name),
                    .text(learner.type2Name ?? ""),
                ],
                links: [1: DexDestination(module: .pokemon, entryID: learner.pokemonID)],
                styles: styles
            )
        }
        learnersTable.setRows(rows, keepsSelection: keepsSelection)
        updateSectionVisibility()
    }

    private func updateSectionVisibility() {
        let hidesEmpty = settings.hidesEmptySections
        descriptionSection.isHidden = hidesEmpty && (currentMove?.description.isEmpty ?? true)
        learnersSection.isHidden = hidesEmpty && currentLearners.isEmpty
    }
}
