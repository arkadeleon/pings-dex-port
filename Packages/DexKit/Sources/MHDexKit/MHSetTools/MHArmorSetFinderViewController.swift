//
//  MHArmorSetFinderViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import Observation

/// A positive activatable skill (`DB_Skl WHERE Pt >= 10`) selectable as a Set Finder target.
struct MHFinderSkillOption: Hashable, Sendable {
    let skillID: Int
    let skillName: String
    let treeID: Int
    let treeName: String
    let points: Int
}

/// Queries for Set Finder target skills.
enum MHFinderSkillOptionQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MHFinderSkillOption] {
        try await database.rows("""
            SELECT A.Skl_ID, B.\(language.column("Skl_Name_")) AS Skl_Name,
                   A.SklTree_ID, C.\(language.column("SklTree_Name_")) AS SklTree_Name, A.Pt
            FROM DB_Skl AS A
            JOIN ID_Skl_Name AS B ON A.Skl_ID = B.Skl_ID
            JOIN ID_SklTree_Name AS C ON A.SklTree_ID = C.SklTree_ID
            WHERE A.Pt >= 10
            ORDER BY A.Skl_ID
            """).map { row throws(DatabaseError) in
            MHFinderSkillOption(
                skillID: try row.int("Skl_ID"),
                skillName: try row.string("Skl_Name"),
                treeID: try row.int("SklTree_ID"),
                treeName: try row.string("SklTree_Name"),
                points: try row.int("Pt")
            )
        }
    }
}

/// Shared observable state between the Set Finder criteria pane and results pane.
@MainActor
@Observable
final class MHArmorSetFinderState {
    var results: [MHArmorSetSearchResult] = []
    var isSearching = false
    var progress: MHArmorSetSearchProgress?
    var statusText = ""
    var searchRevision = 0
}

// MARK: - Left / Middle Pane: Criteria & Skill Picker

final class MHArmorSetFinderCriteriaViewController: NSViewController {
    private let state: MHArmorSetFinderState
    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings
    private let talismanStore = MHTalismanStore.shared
    private let exclusionStore = MHExclusionStore.shared

    private struct RestorableState: Codable, Sendable {
        let hunterClass: Int
        let gender: Int
        let weaponSlots: Int
        let avoidNegativeSkills: Bool
        let maxResults: Int
        let selectedSkillIDs: [Int]
        let skillSearchQuery: String
    }

    private var allSkills: [MHFinderSkillOption] = []
    private var filteredSkills: [MHFinderSkillOption] = []
    private var selectedSkills: [MHFinderSkillOption] = []
    private var pendingRestoredState: RestorableState?
    private var pendingSkillIDs: [Int]?

    private var cachedDataset: MHArmorSetFinderDataset?
    private var loadTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var observeTask: Task<Void, Never>?
    private var countsObserveTask: Task<Void, Never>?

    // Criteria controls
    private let classControl = NSSegmentedControl(
        labels: [MHFinderHunterClass.blademaster.title, MHFinderHunterClass.gunner.title],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let genderControl = NSSegmentedControl(
        labels: [MHFinderHunterGender.male.title, MHFinderHunterGender.female.title],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let weaponSlotControl = NSSegmentedControl(
        labels: ["0", "1", "2", "3"],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let avoidNegativeCheckbox = NSButton(checkboxWithTitle: String(localized: "Avoid Negative Skills", bundle: .module), target: nil, action: nil)
    private let maxResultsPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let talismanButton = NSButton(title: "", target: nil, action: nil)
    private let blacklistButton = NSButton(title: "", target: nil, action: nil)

    // Selected targets table
    private let clearTargetsButton = NSButton(title: String(localized: "Clear", bundle: .module), target: nil, action: nil)
    private let targetsTable = NSTableView()
    private let targetsScroll = NSScrollView()
    private let targetsEmptyLabel = NSTextField(labelWithString: String(localized: "Click + below to add target skills", bundle: .module))

    // Available skills search & table
    private let skillSearchField = NSSearchField()
    private let skillsTable = NSTableView()
    private let skillsScroll = NSScrollView()

    // Footer: Run / Cancel + Progress
    private let runButton = NSButton(title: String(localized: "Run", bundle: .module), target: nil, action: nil)
    private let progressBar = NSProgressIndicator()
    private let statusLabel = NSTextField(labelWithString: "")

    init(state: MHArmorSetFinderState, database: Result<Database, DatabaseError>, settings: DexSettings) {
        self.state = state
        self.database = database
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observeTask = observeChanges({ [settings] in
            settings.gameLanguage
        }) { [weak self] _ in
            self?.reloadSkills()
        }
        countsObserveTask = observeChanges({ [talismanStore, exclusionStore] in
            FinderCountsSnapshot(
                talismans: talismanStore.talismans.count,
                excludedArmor: exclusionStore.excludedArmorIDs.count,
                excludedJewels: exclusionStore.excludedJewelIDs.count
            )
        }) { [weak self] snapshot in
            self?.updateStoreButtons(snapshot)
        }
        reloadSkills()
        updateStoreButtons(FinderCountsSnapshot(
            talismans: talismanStore.talismans.count,
            excludedArmor: exclusionStore.excludedArmorIDs.count,
            excludedJewels: exclusionStore.excludedJewelIDs.count
        ))
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observeTask?.cancel()
        observeTask = nil
        countsObserveTask?.cancel()
        countsObserveTask = nil
        loadTask?.cancel()
        loadTask = nil
    }

    deinit {
        searchTask?.cancel()
    }

    // MARK: - UI Setup

    private func configureUI() {
        classControl.selectedSegment = 0
        classControl.controlSize = .small
        classControl.target = self
        classControl.action = #selector(criteriaChanged(_:))
        genderControl.selectedSegment = 0
        genderControl.controlSize = .small
        genderControl.target = self
        genderControl.action = #selector(criteriaChanged(_:))
        weaponSlotControl.selectedSegment = 0
        weaponSlotControl.controlSize = .small
        weaponSlotControl.target = self
        weaponSlotControl.action = #selector(criteriaChanged(_:))

        avoidNegativeCheckbox.controlSize = .small
        avoidNegativeCheckbox.target = self
        avoidNegativeCheckbox.action = #selector(criteriaChanged(_:))

        maxResultsPopUp.controlSize = .small
        maxResultsPopUp.target = self
        maxResultsPopUp.action = #selector(criteriaChanged(_:))
        for limit in [50, 100, 200] {
            let item = NSMenuItem(title: String(localized: "Top \(limit)", bundle: .module), action: nil, keyEquivalent: "")
            item.tag = limit
            maxResultsPopUp.menu?.addItem(item)
        }
        maxResultsPopUp.selectItem(withTag: 100)

        talismanButton.bezelStyle = .rounded
        talismanButton.controlSize = .small
        talismanButton.target = self
        talismanButton.action = #selector(openTalismansPressed(_:))

        blacklistButton.bezelStyle = .rounded
        blacklistButton.controlSize = .small
        blacklistButton.target = self
        blacklistButton.action = #selector(openBlacklistPressed(_:))

        let row1 = NSStackView(views: [classControl, genderControl])
        row1.orientation = .horizontal
        row1.spacing = 8

        let slotLabel = NSTextField(labelWithString: String(localized: "Weapon Slots", bundle: .module))
        slotLabel.font = .systemFont(ofSize: 11)
        slotLabel.textColor = .secondaryLabelColor
        let row2 = NSStackView(views: [slotLabel, weaponSlotControl, NSView(), maxResultsPopUp])
        row2.orientation = .horizontal
        row2.alignment = .centerY
        row2.spacing = 6

        let row3 = NSStackView(views: [avoidNegativeCheckbox, NSView()])
        row3.orientation = .horizontal

        let row4 = NSStackView(views: [talismanButton, blacklistButton, NSView()])
        row4.orientation = .horizontal
        row4.spacing = 8

        let criteriaBox = NSStackView(views: [row1, row2, row3, row4])
        criteriaBox.orientation = .vertical
        criteriaBox.alignment = .leading
        criteriaBox.spacing = 8

        // Selected targets header & table
        let targetsHeaderLabel = NSTextField(labelWithString: String(localized: "Target Skills", bundle: .module))
        targetsHeaderLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        clearTargetsButton.bezelStyle = .rounded
        clearTargetsButton.controlSize = .mini
        clearTargetsButton.target = self
        clearTargetsButton.action = #selector(clearTargetsPressed(_:))

        let targetsHeaderRow = NSStackView(views: [targetsHeaderLabel, NSView(), clearTargetsButton])
        targetsHeaderRow.orientation = .horizontal
        targetsHeaderRow.alignment = .centerY

        let targetCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Target"))
        targetCol.resizingMask = .autoresizingMask
        targetsTable.addTableColumn(targetCol)
        targetsTable.headerView = nil
        targetsTable.rowHeight = 26
        targetsTable.style = .inset
        targetsTable.usesAlternatingRowBackgroundColors = true
        targetsTable.dataSource = self
        targetsTable.delegate = self
        targetsTable.target = self
        targetsTable.doubleAction = #selector(targetDoubleClicked(_:))
        targetsScroll.documentView = targetsTable
        targetsScroll.hasVerticalScroller = true
        targetsScroll.drawsBackground = false

        targetsEmptyLabel.font = .systemFont(ofSize: 11)
        targetsEmptyLabel.textColor = .tertiaryLabelColor
        targetsEmptyLabel.alignment = .center

        // Available skills header, search & table
        let availHeaderLabel = NSTextField(labelWithString: String(localized: "Skill", bundle: .module))
        availHeaderLabel.font = .systemFont(ofSize: 12, weight: .semibold)

        skillSearchField.placeholderString = String(localized: "Search Skills…", bundle: .module)
        skillSearchField.controlSize = .small
        skillSearchField.sendsSearchStringImmediately = true
        skillSearchField.target = self
        skillSearchField.action = #selector(skillSearchChanged(_:))

        let skillCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Skill"))
        skillCol.resizingMask = .autoresizingMask
        skillsTable.addTableColumn(skillCol)
        skillsTable.headerView = nil
        skillsTable.rowHeight = 28
        skillsTable.style = .inset
        skillsTable.usesAlternatingRowBackgroundColors = true
        skillsTable.dataSource = self
        skillsTable.delegate = self
        skillsTable.target = self
        skillsTable.doubleAction = #selector(skillDoubleClicked(_:))
        skillsScroll.documentView = skillsTable
        skillsScroll.hasVerticalScroller = true
        skillsScroll.drawsBackground = false

        // Footer: Run / Cancel + Progress
        runButton.bezelStyle = .rounded
        runButton.keyEquivalent = "\r"
        runButton.target = self
        runButton.action = #selector(runOrCancelPressed(_:))

        progressBar.style = .bar
        progressBar.isIndeterminate = false
        progressBar.minValue = 0
        progressBar.maxValue = 1
        progressBar.doubleValue = 0
        progressBar.isHidden = true

        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.stringValue = String(localized: "Add target skills and click Run.", bundle: .module)

        let footerTopRow = NSStackView(views: [statusLabel, NSView(), runButton])
        footerTopRow.orientation = .horizontal
        footerTopRow.alignment = .centerY
        footerTopRow.spacing = 8

        let footerStack = NSStackView(views: [progressBar, footerTopRow])
        footerStack.orientation = .vertical
        footerStack.alignment = .leading
        footerStack.spacing = 6

        for v in [criteriaBox, targetsHeaderRow, targetsScroll, targetsEmptyLabel, availHeaderLabel, skillSearchField, skillsScroll, footerStack] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }

        NSLayoutConstraint.activate([
            criteriaBox.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            criteriaBox.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            criteriaBox.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            row2.widthAnchor.constraint(equalTo: criteriaBox.widthAnchor),

            targetsHeaderRow.topAnchor.constraint(equalTo: criteriaBox.bottomAnchor, constant: 12),
            targetsHeaderRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            targetsHeaderRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            targetsScroll.topAnchor.constraint(equalTo: targetsHeaderRow.bottomAnchor, constant: 4),
            targetsScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            targetsScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            targetsScroll.heightAnchor.constraint(equalToConstant: 120),

            targetsEmptyLabel.centerXAnchor.constraint(equalTo: targetsScroll.centerXAnchor),
            targetsEmptyLabel.centerYAnchor.constraint(equalTo: targetsScroll.centerYAnchor),
            targetsEmptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            targetsEmptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),

            availHeaderLabel.topAnchor.constraint(equalTo: targetsScroll.bottomAnchor, constant: 10),
            availHeaderLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),

            skillSearchField.topAnchor.constraint(equalTo: availHeaderLabel.bottomAnchor, constant: 4),
            skillSearchField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            skillSearchField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            skillsScroll.topAnchor.constraint(equalTo: skillSearchField.bottomAnchor, constant: 6),
            skillsScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skillsScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skillsScroll.bottomAnchor.constraint(equalTo: footerStack.topAnchor, constant: -10),

            footerStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            footerStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            footerStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -12),
            progressBar.widthAnchor.constraint(equalTo: footerStack.widthAnchor),
            footerTopRow.widthAnchor.constraint(equalTo: footerStack.widthAnchor),
        ])

        applyPendingRestoredStateIfNeeded()
        updateButtonsState()
    }

    // MARK: - State Restoration

    func encodeRestorableState() -> Data? {
        if let pending = pendingRestoredState {
            return try? JSONEncoder().encode(pending)
        }
        let snapshot = RestorableState(
            hunterClass: classControl.selectedSegment,
            gender: genderControl.selectedSegment,
            weaponSlots: weaponSlotControl.selectedSegment,
            avoidNegativeSkills: avoidNegativeCheckbox.state == .on,
            maxResults: maxResultsPopUp.selectedTag() > 0 ? maxResultsPopUp.selectedTag() : 100,
            selectedSkillIDs: pendingSkillIDs ?? selectedSkills.map(\.skillID),
            skillSearchQuery: skillSearchField.stringValue
        )
        return try? JSONEncoder().encode(snapshot)
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data) else { return }
        pendingRestoredState = restored
        if isViewLoaded {
            applyPendingRestoredStateIfNeeded()
        }
    }

    private func applyPendingRestoredStateIfNeeded() {
        guard let restored = pendingRestoredState else { return }
        pendingRestoredState = nil
        if (0..<classControl.segmentCount).contains(restored.hunterClass) {
            classControl.selectedSegment = restored.hunterClass
        }
        if (0..<genderControl.segmentCount).contains(restored.gender) {
            genderControl.selectedSegment = restored.gender
        }
        if (0..<weaponSlotControl.segmentCount).contains(restored.weaponSlots) {
            weaponSlotControl.selectedSegment = restored.weaponSlots
        }
        avoidNegativeCheckbox.state = restored.avoidNegativeSkills ? .on : .off
        if maxResultsPopUp.indexOfItem(withTag: restored.maxResults) != -1 {
            maxResultsPopUp.selectItem(withTag: restored.maxResults)
        }
        skillSearchField.stringValue = restored.skillSearchQuery
        if allSkills.isEmpty {
            pendingSkillIDs = restored.selectedSkillIDs
        } else {
            let byID = Dictionary(uniqueKeysWithValues: allSkills.map { ($0.skillID, $0) })
            selectedSkills = restored.selectedSkillIDs.compactMap { byID[$0] }
            targetsTable.reloadData()
        }
        applySkillSearch()
        updateButtonsState()
    }

    // MARK: - Data & Filtering

    private func reloadSkills() {
        let language = settings.gameLanguage
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            guard case .success(let database) = self.database else { return }
            do {
                let loaded = try await MHFinderSkillOptionQueries.all(in: database, language: language)
                guard !Task.isCancelled else { return }
                self.allSkills = loaded
                // Refresh localized names of already-selected targets
                let byID = Dictionary(uniqueKeysWithValues: loaded.map { ($0.skillID, $0) })
                if let pendingSkillIDs = self.pendingSkillIDs {
                    self.pendingSkillIDs = nil
                    self.selectedSkills = pendingSkillIDs.compactMap { byID[$0] }
                } else {
                    self.selectedSkills = self.selectedSkills.compactMap { byID[$0.skillID] ?? $0 }
                }
                self.applySkillSearch()
                self.targetsTable.reloadData()
                self.updateButtonsState()
            } catch {
                // Keep previous state.
            }
        }
    }

    private func applySkillSearch() {
        let query = skillSearchField.stringValue.trimmingCharacters(in: .whitespaces)
        if query.isEmpty {
            filteredSkills = allSkills
        } else {
            filteredSkills = allSkills.filter {
                $0.skillName.localizedStandardContains(query) || $0.treeName.localizedStandardContains(query)
            }
        }
        skillsTable.reloadData()
    }

    private func updateStoreButtons(_ snapshot: FinderCountsSnapshot) {
        talismanButton.title = String(localized: "My Talisman (\(snapshot.talismans))…", bundle: .module)
        let exclTotal = snapshot.excludedArmor + snapshot.excludedJewels
        blacklistButton.title = String(localized: "Blacklist (\(exclTotal))…", bundle: .module)
    }

    private func updateButtonsState() {
        targetsScroll.isHidden = selectedSkills.isEmpty
        targetsEmptyLabel.isHidden = !selectedSkills.isEmpty
        clearTargetsButton.isEnabled = !selectedSkills.isEmpty && !state.isSearching
        if state.isSearching {
            runButton.title = String(localized: "Cancel", bundle: .module)
            runButton.isEnabled = true
            progressBar.isHidden = false
        } else {
            runButton.title = String(localized: "Run", bundle: .module)
            runButton.isEnabled = !selectedSkills.isEmpty
            progressBar.isHidden = true
        }
    }

    // MARK: - Actions

    @objc private func openTalismansPressed(_ sender: Any?) {
        MHTalismanWindowController.shared.showWindow(sender)
    }

    @objc private func openBlacklistPressed(_ sender: Any?) {
        let sheet = MHExclusionSheetViewController()
        presentAsSheet(sheet)
    }

    @objc private func criteriaChanged(_ sender: Any?) {
        view.window?.invalidateRestorableState()
    }

    @objc private func skillSearchChanged(_ sender: Any?) {
        applySkillSearch()
        view.window?.invalidateRestorableState()
    }

    @objc private func skillDoubleClicked(_ sender: Any?) {
        let row = skillsTable.clickedRow
        guard row >= 0 && row < filteredSkills.count else { return }
        addTargetSkill(filteredSkills[row])
    }

    @objc private func addSkillButtonPressed(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0 && row < filteredSkills.count else { return }
        addTargetSkill(filteredSkills[row])
    }

    @objc private func targetDoubleClicked(_ sender: Any?) {
        let row = targetsTable.clickedRow
        guard row >= 0 && row < selectedSkills.count else { return }
        removeTargetSkill(at: row)
    }

    @objc private func removeTargetButtonPressed(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0 && row < selectedSkills.count else { return }
        removeTargetSkill(at: row)
    }

    @objc private func clearTargetsPressed(_ sender: Any?) {
        pendingSkillIDs = nil
        selectedSkills.removeAll()
        targetsTable.reloadData()
        updateButtonsState()
        view.window?.invalidateRestorableState()
    }

    private func addTargetSkill(_ skill: MHFinderSkillOption) {
        pendingSkillIDs = nil
        if let existingIdx = selectedSkills.firstIndex(where: { $0.treeID == skill.treeID }) {
            selectedSkills[existingIdx] = skill
        } else {
            selectedSkills.append(skill)
        }
        targetsTable.reloadData()
        updateButtonsState()
        view.window?.invalidateRestorableState()
    }

    private func removeTargetSkill(at index: Int) {
        pendingSkillIDs = nil
        selectedSkills.remove(at: index)
        targetsTable.reloadData()
        updateButtonsState()
        view.window?.invalidateRestorableState()
    }

    @objc private func runOrCancelPressed(_ sender: Any?) {
        if state.isSearching {
            searchTask?.cancel()
            searchTask = nil
            state.isSearching = false
            state.statusText = String(localized: "Search cancelled.", bundle: .module)
            statusLabel.stringValue = state.statusText
            updateButtonsState()
            return
        }

        guard !selectedSkills.isEmpty else { return }
        startSearch()
    }

    private func startSearch() {
        searchTask?.cancel()

        let query = MHArmorSetSearchQuery(
            hunterClass: classControl.selectedSegment == 1 ? .gunner : .blademaster,
            gender: genderControl.selectedSegment == 1 ? .female : .male,
            weaponSlots: max(0, weaponSlotControl.selectedSegment),
            targets: selectedSkills.map { MHSkillTarget(treeID: $0.treeID, requiredPoints: $0.points) },
            talismans: talismanStore.talismans,
            excludedArmorIDs: exclusionStore.excludedArmorIDs,
            excludedJewelIDs: exclusionStore.excludedJewelIDs,
            avoidNegativeSkills: avoidNegativeCheckbox.state == .on,
            maxResults: maxResultsPopUp.selectedTag() > 0 ? maxResultsPopUp.selectedTag() : 100
        )

        state.isSearching = true
        state.progress = nil
        state.statusText = String(localized: "Searching…", bundle: .module)
        statusLabel.stringValue = state.statusText
        progressBar.doubleValue = 0
        updateButtonsState()

        let existingDataset = cachedDataset
        let rules = MHSetToolsConfiguration.current.skillRules
        let excludeZeroPriceJewels = MHSetToolsConfiguration.current.excludeZeroPriceJewels
        searchTask = Task { [weak self] in
            guard let self else { return }
            let dataset: MHArmorSetFinderDataset
            if let existingDataset {
                dataset = existingDataset
            } else {
                guard case .success(let database) = self.database else {
                    self.finishSearch(results: [], message: String(localized: "Database unavailable.", bundle: .module))
                    return
                }
                do {
                    let loaded = try await MHArmorSetFinderDataset.load(from: database, rules: rules, excludeZeroPriceJewels: excludeZeroPriceJewels)
                    self.cachedDataset = loaded
                    dataset = loaded
                } catch {
                    self.finishSearch(results: [], message: error.localizedDescription)
                    return
                }
            }

            guard !Task.isCancelled else { return }

            let startTime = Date()
            let onProgress: @Sendable (MHArmorSetSearchProgress) -> Void = { [weak self] progress in
                Task { @MainActor in
                    guard let self, self.state.isSearching else { return }
                    self.state.progress = progress
                    self.progressBar.doubleValue = progress.fractionCompleted
                    self.statusLabel.stringValue = String(localized: "Found \(progress.resultsFound) sets…", bundle: .module)
                }
            }
            let results = await Task.detached(priority: .userInitiated) {
                await MHArmorSetFinder.search(query: query, dataset: dataset, rules: rules, onProgress: onProgress)
            }.value

            guard !Task.isCancelled else { return }
            let elapsedMs = Int(Date().timeIntervalSince(startTime) * 1000)
            let msg = String(localized: "Found \(results.count) sets (\(elapsedMs) ms)", bundle: .module)
            self.finishSearch(results: results, message: msg)
        }
    }

    private func finishSearch(results: [MHArmorSetSearchResult], message: String) {
        state.results = results
        state.searchRevision += 1
        state.isSearching = false
        state.statusText = message
        statusLabel.stringValue = message
        updateButtonsState()
    }
}

extension MHArmorSetFinderCriteriaViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        tableView === targetsTable ? selectedSkills.count : filteredSkills.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        if tableView === targetsTable {
            let skill = selectedSkills[row]
            let id = NSUserInterfaceItemIdentifier("TargetSkillCell")
            let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? FinderSkillActionCellView) ?? {
                let v = FinderSkillActionCellView(
                    symbolName: "minus.circle.fill",
                    accessibilityTitle: String(localized: "Remove", bundle: .module),
                    target: self,
                    action: #selector(removeTargetButtonPressed(_:))
                )
                v.identifier = id
                return v
            }()
            cell.configure(
                title: skill.skillName,
                subtitle: "\(skill.treeName) +\(skill.points)",
                tag: row
            )
            return cell
        } else {
            let skill = filteredSkills[row]
            let id = NSUserInterfaceItemIdentifier("AvailSkillCell")
            let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? FinderSkillActionCellView) ?? {
                let v = FinderSkillActionCellView(
                    symbolName: "plus.circle.fill",
                    accessibilityTitle: String(localized: "Add", bundle: .module),
                    target: self,
                    action: #selector(addSkillButtonPressed(_:))
                )
                v.identifier = id
                return v
            }()
            cell.configure(
                title: skill.skillName,
                subtitle: "\(skill.treeName) +\(skill.points)",
                tag: row
            )
            return cell
        }
    }
}

private final class FinderSkillActionCellView: NSTableCellView {
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let actionButton = NSButton()

    init(symbolName: String, accessibilityTitle: String, target: AnyObject, action: Selector) {
        super.init(frame: .zero)
        titleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        titleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.font = .systemFont(ofSize: 11)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        actionButton.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: accessibilityTitle)
        actionButton.toolTip = accessibilityTitle
        actionButton.setAccessibilityLabel(accessibilityTitle)
        actionButton.isBordered = false
        actionButton.controlSize = .small
        actionButton.contentTintColor = .secondaryLabelColor
        actionButton.target = target
        actionButton.action = action

        let row = NSStackView(views: [titleLabel, subtitleLabel, NSView(), actionButton])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false

        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(title: String, subtitle: String, tag: Int) {
        titleLabel.stringValue = title
        subtitleLabel.stringValue = subtitle
        actionButton.tag = tag
    }
}

// MARK: - Right Pane: Results Table & Live Set Preview

final class MHArmorSetFinderResultsViewController: NSViewController {
    private let state: MHArmorSetFinderState
    private let database: Result<Database, DatabaseError>
    private let settings: DexSettings

    private var armorByID: [Int : MHSetArmor] = [:]
    private var skillTreeNamesByID: [Int : String] = [:]
    private var catalogLanguage: GameLanguage?

    private let headerTitleLabel = NSTextField(labelWithString: "")
    private let copyCodeButton = NSButton(title: String(localized: "Copy Set Code", bundle: .module), target: nil, action: nil)
    private let openInBuilderButton = NSButton(title: String(localized: "Open in Set Builder", bundle: .module), target: nil, action: nil)

    private let splitView = NSSplitView()
    private var resultsTable: ListTable<FinderResultRow>!
    private let emptyStateView = EmptyStateView(
        title: String(localized: "No Search Results", bundle: .module),
        message: String(localized: "Choose target skills on the left and click Run to find matching armor sets.", bundle: .module)
    )

    // Bottom preview area
    private let previewScroll = NSScrollView()
    private let previewTextView = NSTextView()

    private var observeTask: Task<Void, Never>?
    private var catalogTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?

    init(state: MHArmorSetFinderState, database: Result<Database, DatabaseError>, settings: DexSettings) {
        self.state = state
        self.database = database
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observeTask = observeChanges({ [state, settings] in
            FinderResultsObservation(
                revision: state.searchRevision,
                language: settings.gameLanguage
            )
        }) { [weak self] _ in
            self?.reloadCatalogAndRows()
        }
        reloadCatalogAndRows()
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observeTask?.cancel()
        observeTask = nil
        catalogTask?.cancel()
        catalogTask = nil
        previewTask?.cancel()
        previewTask = nil
    }

    // MARK: - UI Setup

    private func configureUI() {
        headerTitleLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        headerTitleLabel.stringValue = String(localized: "Result", bundle: .module)

        copyCodeButton.bezelStyle = .rounded
        copyCodeButton.controlSize = .small
        copyCodeButton.target = self
        copyCodeButton.action = #selector(copySetCodePressed(_:))
        copyCodeButton.isEnabled = false

        openInBuilderButton.bezelStyle = .rounded
        openInBuilderButton.controlSize = .small
        openInBuilderButton.target = self
        openInBuilderButton.action = #selector(openInBuilderPressed(_:))
        openInBuilderButton.isEnabled = false

        let headerSpacer = NSView()
        headerSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        headerSpacer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let headerBar = NSStackView(views: [headerTitleLabel, headerSpacer, copyCodeButton, openInBuilderButton])
        headerBar.orientation = .horizontal
        headerBar.alignment = .centerY
        headerBar.spacing = 8
        headerBar.setHuggingPriority(.required, for: .vertical)
        headerBar.translatesAutoresizingMaskIntoConstraints = false

        configureResultsTable()
        configurePreviewArea()

        splitView.isVertical = false
        splitView.dividerStyle = .thin
        splitView.translatesAutoresizingMaskIntoConstraints = false

        let topPane = NSView()
        resultsTable.scrollView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.translatesAutoresizingMaskIntoConstraints = false
        topPane.addSubview(resultsTable.scrollView)
        topPane.addSubview(emptyStateView)
        NSLayoutConstraint.activate([
            resultsTable.scrollView.topAnchor.constraint(equalTo: topPane.topAnchor),
            resultsTable.scrollView.bottomAnchor.constraint(equalTo: topPane.bottomAnchor),
            resultsTable.scrollView.leadingAnchor.constraint(equalTo: topPane.leadingAnchor),
            resultsTable.scrollView.trailingAnchor.constraint(equalTo: topPane.trailingAnchor),

            emptyStateView.centerXAnchor.constraint(equalTo: topPane.centerXAnchor),
            emptyStateView.centerYAnchor.constraint(equalTo: topPane.centerYAnchor),
            emptyStateView.leadingAnchor.constraint(greaterThanOrEqualTo: topPane.leadingAnchor, constant: 20),
            emptyStateView.trailingAnchor.constraint(lessThanOrEqualTo: topPane.trailingAnchor, constant: -20),
        ])

        splitView.addArrangedSubview(topPane)
        splitView.addArrangedSubview(previewScroll)
        splitView.setHoldingPriority(.defaultLow, forSubviewAt: 0)
        splitView.setHoldingPriority(.defaultHigh, forSubviewAt: 1)

        view.addSubview(headerBar)
        view.addSubview(splitView)

        let preferredPreviewHeight = previewScroll.heightAnchor.constraint(equalToConstant: 220)
        preferredPreviewHeight.priority = .defaultLow

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            headerBar.heightAnchor.constraint(equalToConstant: 26),

            splitView.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 8),
            splitView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splitView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            splitView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            topPane.heightAnchor.constraint(greaterThanOrEqualToConstant: 200),
            previewScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 160),
            preferredPreviewHeight,
        ])
    }

    private func configureResultsTable() {
        let cols: [TableColumnSpec<FinderResultRow>] = [
            .identifier("Rank", title: "#", width: 34) { $0.rank },
            .text("Head", title: ArmorPart.head.title, width: 130, isHideable: false, icon: \.headIcon) { $0.headName },
            .text("Chest", title: ArmorPart.chest.title, width: 130, icon: \.chestIcon) { $0.chestName },
            .text("Arms", title: ArmorPart.arms.title, width: 130, icon: \.armsIcon) { $0.armsName },
            .text("Waist", title: ArmorPart.waist.title, width: 130, icon: \.waistIcon) { $0.waistName },
            .text("Legs", title: ArmorPart.legs.title, width: 130, icon: \.legsIcon) { $0.legsName },
            .text("Talisman", title: String(localized: "Talisman", bundle: .module), width: 150) { $0.talismanText },
            .number("MaxDef", title: String(localized: "Max Def.", bundle: .module), width: 64) { $0.result.maxDefense },
            .number("Def", title: String(localized: "Def.", bundle: .module), width: 54) { $0.result.defense },
            .number("Free", title: String(localized: "Free Slots", bundle: .module), width: 64) { $0.result.unusedSlots },
        ]

        resultsTable = ListTable(autosaveName: "ArmorSetFinderResultsTable", columns: cols, id: \.id)
        resultsTable.onSelectionChange = { [weak self] row in
            self?.updateSelection(row)
        }
        resultsTable.tableView.onOpen = { [weak self] rowIndex in
            guard let self, self.resultsTable.rows.indices.contains(rowIndex) else { return }
            self.openInSetBuilder(self.resultsTable.rows[rowIndex].result.armorSet)
        }
        resultsTable.tableView.menuForRow = { [weak self] rowIndex in
            guard let self, rowIndex >= 0 && rowIndex < self.resultsTable.rows.count else { return nil }
            let set = self.resultsTable.rows[rowIndex].result.armorSet
            let menu = NSMenu()
            let openItem = NSMenuItem(title: String(localized: "Open in Set Builder", bundle: .module), action: #selector(self.contextOpenInBuilder(_:)), keyEquivalent: "")
            openItem.target = self
            openItem.representedObject = set
            menu.addItem(openItem)

            let copyItem = NSMenuItem(title: String(localized: "Copy Set Code", bundle: .module), action: #selector(self.contextCopySetCode(_:)), keyEquivalent: "")
            copyItem.target = self
            copyItem.representedObject = set
            menu.addItem(copyItem)
            return menu
        }
    }

    private func configurePreviewArea() {
        previewTextView.isEditable = false
        previewTextView.isSelectable = true
        previewTextView.drawsBackground = false
        previewTextView.textContainerInset = NSSize(width: 14, height: 10)
        previewTextView.font = .systemFont(ofSize: 12)
        previewTextView.autoresizingMask = [.width]

        previewScroll.documentView = previewTextView
        previewScroll.hasVerticalScroller = true
        previewScroll.drawsBackground = false
    }

    // MARK: - Reload & Preview

    private func reloadCatalogAndRows() {
        let language = settings.gameLanguage
        if catalogLanguage == language && !armorByID.isEmpty {
            rebuildResultRows()
            return
        }
        catalogTask?.cancel()
        catalogTask = Task { [weak self] in
            guard let self else { return }
            guard case .success(let database) = self.database else { return }
            do {
                let loadedArmor = try await MHSetArmorQueries.all(in: database, language: language)
                let loadedTrees = try await MHTalismanQueries.skillTreeOptions(in: database, language: language)
                guard !Task.isCancelled else { return }
                self.armorByID = Dictionary(uniqueKeysWithValues: loadedArmor.map { ($0.id, $0) })
                self.skillTreeNamesByID = Dictionary(uniqueKeysWithValues: loadedTrees.map { ($0.id, $0.name) })
                self.catalogLanguage = language
                self.rebuildResultRows()
            } catch {
                // Keep previous state.
            }
        }
    }

    private func rebuildResultRows() {
        let results = state.results
        headerTitleLabel.stringValue = results.isEmpty
            ? String(localized: "Result", bundle: .module)
            : String(localized: "Results (\(results.count))", bundle: .module)
        emptyStateView.isHidden = !results.isEmpty
        resultsTable.scrollView.isHidden = results.isEmpty

        let rows: [FinderResultRow] = results.enumerated().map { idx, res in
            let set = res.armorSet
            let head = set.headID.flatMap { armorByID[$0] }
            let chest = set.chestID.flatMap { armorByID[$0] }
            let arms = set.armsID.flatMap { armorByID[$0] }
            let waist = set.waistID.flatMap { armorByID[$0] }
            let legs = set.legsID.flatMap { armorByID[$0] }

            return FinderResultRow(
                id: idx + 1,
                rank: idx + 1,
                result: res,
                headIcon: head?.iconName ?? "",
                headName: head?.name ?? "–",
                chestIcon: chest?.iconName ?? "",
                chestName: chest?.name ?? "–",
                armsIcon: arms?.iconName ?? "",
                armsName: arms?.name ?? "–",
                waistIcon: waist?.iconName ?? "",
                waistName: waist?.name ?? "–",
                legsIcon: legs?.iconName ?? "",
                legsName: legs?.name ?? "–",
                talismanText: formatTalisman(set.talisman)
            )
        }
        resultsTable.setRows(rows)
        if let first = rows.first {
            resultsTable.select(id: first.id)
            updateSelection(first)
        } else {
            updateSelection(nil)
        }
    }

    private func formatTalisman(_ talisman: MHTalisman?) -> String {
        guard let talisman else { return "–" }
        var parts: [String] = []
        if talisman.skillTree1ID > 0 {
            let name = skillTreeNamesByID[talisman.skillTree1ID] ?? "#\(talisman.skillTree1ID)"
            parts.append("\(name) \(NumberText.signedOrDash(talisman.skillTree1Points))")
        }
        if let t2 = talisman.skillTree2ID, t2 > 0 {
            let name = skillTreeNamesByID[t2] ?? "#\(t2)"
            parts.append("\(name) \(NumberText.signedOrDash(talisman.skillTree2Points))")
        }
        let slotStr = String(repeating: "◯", count: talisman.slots) + String(repeating: "–", count: max(0, 3 - talisman.slots))
        if parts.isEmpty { return slotStr }
        return "\(parts.joined(separator: ", ")) \(slotStr)"
    }

    private func updateSelection(_ row: FinderResultRow?) {
        let hasSelection = row != nil
        copyCodeButton.isEnabled = hasSelection
        openInBuilderButton.isEnabled = hasSelection

        guard let row else {
            previewTextView.string = ""
            return
        }

        let set = row.result.armorSet
        let language = settings.gameLanguage
        previewTask?.cancel()
        previewTask = Task { [weak self] in
            guard let self else { return }
            guard case .success(let database) = self.database else { return }
            do {
                let summary = try await MHArmorSetSummaryQueries.load(for: set, in: database, language: language, rules: MHSetToolsConfiguration.current.skillRules)
                guard !Task.isCancelled else { return }
                self.renderPreview(set: set, summary: summary, unusedSlots: row.result.unusedSlots)
            } catch {
                // Ignore cancellation.
            }
        }
    }

    private func renderPreview(set: MHArmorSet, summary: MHArmorSetSummary, unusedSlots: Int) {
        let out = NSMutableAttributedString()
        let headingAttrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.labelColor,
        ]
        let bodyAttrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: 12),
            .foregroundColor: NSColor.labelColor,
        ]
        let mutedAttrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]
        let positiveAttrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.systemGreen,
        ]
        let negativeAttrs: [NSAttributedString.Key : Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.systemRed,
        ]

        // 1. Defense & Resistances summary
        let resText = zip(ResistanceShade.titles, summary.resistancesTotal)
            .map { "\($0.0) \(NumberText.signedOrDash($0.1))" }
            .joined(separator: " · ")
        out.append(NSAttributedString(
            string: String(localized: "Defense: \(summary.defenseTotal)–\(summary.maxDefenseTotal)  ·  Free Slots: \(unusedSlots)\n", bundle: .module),
            attributes: headingAttrs
        ))
        out.append(NSAttributedString(string: "\(resText)\n\n", attributes: mutedAttrs))

        // 2. Activated Skills
        out.append(NSAttributedString(string: String(localized: "Activated Skills\n", bundle: .module), attributes: headingAttrs))
        let activated = summary.skillBreakdowns.filter { $0.activatedSkill != nil }
        for bd in activated {
            if let skill = bd.activatedSkill {
                let attrs = skill.points < 0 ? negativeAttrs : positiveAttrs
                out.append(NSAttributedString(string: "• \(skill.name)", attributes: attrs))
                out.append(NSAttributedString(string: "  (\(bd.treeName) \(NumberText.signedOrDash(bd.total)))\n", attributes: mutedAttrs))
            }
        }
        out.append(NSAttributedString(string: "\n", attributes: bodyAttrs))

        // 3. Equipment & Decorations
        out.append(NSAttributedString(string: String(localized: "Equipment & Decorations\n", bundle: .module), attributes: headingAttrs))
        for slot in MHEquipmentSlot.allCases {
            let jewelNames = set.jewels(for: slot).compactMap { summary.jewelsByID[$0]?.displayName }
            let jewelsSuffix = jewelNames.isEmpty ? "" : "  [\(jewelNames.joined(separator: ", "))]"
            let pieceName: String
            switch slot {
            case .weapon:
                pieceName = String(localized: "Weapon (\(set.weaponSlots) Slots)", bundle: .module)
            case .head, .chest, .arms, .waist, .legs:
                let part = slot.armorPart!
                pieceName = summary.armorByPart[part]?.name ?? "–"
            case .talisman:
                pieceName = formatTalisman(set.talisman)
            }
            out.append(NSAttributedString(string: "\(slot.title): ", attributes: mutedAttrs))
            out.append(NSAttributedString(string: pieceName, attributes: bodyAttrs))
            if !jewelsSuffix.isEmpty {
                out.append(NSAttributedString(string: jewelsSuffix, attributes: mutedAttrs))
            }
            out.append(NSAttributedString(string: "\n", attributes: bodyAttrs))
        }

        previewTextView.textStorage?.setAttributedString(out)
    }

    // MARK: - Actions

    @objc private func openInBuilderPressed(_ sender: Any?) {
        guard let row = resultsTable.selectedRow else { return }
        openInSetBuilder(row.result.armorSet)
    }

    @objc private func copySetCodePressed(_ sender: Any?) {
        guard let row = resultsTable.selectedRow else { return }
        copySetCode(row.result.armorSet)
    }

    @objc private func contextOpenInBuilder(_ sender: NSMenuItem) {
        guard let set = sender.representedObject as? MHArmorSet else { return }
        openInSetBuilder(set)
    }

    @objc private func contextCopySetCode(_ sender: NSMenuItem) {
        guard let set = sender.representedObject as? MHArmorSet else { return }
        copySetCode(set)
    }

    private func openInSetBuilder(_ armorSet: MHArmorSet) {
        if let docController = NSDocumentController.shared as? MHArmorSetDocumentController {
            docController.openNewDocument(with: armorSet)
        }
    }

    private func copySetCode(_ armorSet: MHArmorSet) {
        let code = armorSet.exportSetCode()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
    }
}

// MARK: - Helper Types

private struct FinderResultRow {
    let id: Int
    let rank: Int
    let result: MHArmorSetSearchResult
    let headIcon: String
    let headName: String
    let chestIcon: String
    let chestName: String
    let armsIcon: String
    let armsName: String
    let waistIcon: String
    let waistName: String
    let legsIcon: String
    let legsName: String
    let talismanText: String
}

nonisolated private struct FinderCountsSnapshot: Equatable, Sendable {
    let talismans: Int
    let excludedArmor: Int
    let excludedJewels: Int
}

nonisolated private struct FinderResultsObservation: Equatable, Sendable {
    let revision: Int
    let language: GameLanguage
}
