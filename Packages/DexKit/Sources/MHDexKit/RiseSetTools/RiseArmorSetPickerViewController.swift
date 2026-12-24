//
//  RiseArmorSetPickerViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import Observation

/// What the right-hand picker panel of an `ArmorSetWindowController` is currently choosing.
enum RiseArmorSetPickerTarget: Equatable {
    case armor(ArmorPart)
    case decoration(slot: RiseEquipmentSlot, socketIndex: Int, maxSlotLevel: Int)
    case rampageDecoration(maxSlotLevel: Int)
    case talisman
}

/// Collapsible right-hand picker panel inside the Armor Set Builder document window.
/// Switches between Armor, Decoration, Rampage Decoration, and Talisman selection modes.
final class RiseArmorSetPickerViewController: NSViewController {
    private let appContext: DexAppContext

    init(appContext: DexAppContext = .current) {
        self.appContext = appContext
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var onSelectArmor: ((ArmorPart, RiseSetArmor?) -> Void)?
    var onSelectDecoration: ((RiseEquipmentSlot, Int, RiseSetDecoration?) -> Void)?
    var onSelectRampageDecoration: ((RiseSetRampageDecoration?) -> Void)?
    var onSelectTalisman: ((RiseTalisman?) -> Void)?
    var onManageTalismans: (() -> Void)?

    private var target: RiseArmorSetPickerTarget = .armor(.head)

    private var allArmor: [RiseSetArmor] = []
    private var allDecorations: [RiseSetDecoration] = []
    private var allRampageDecorations: [RiseSetRampageDecoration] = []
    private var skillTreeOptions: [RiseTalismanSkillTreeOption] = []
    private var loadedLanguage: GameLanguage?
    private var loadTask: Task<Void, Never>?
    private var observeTask: Task<Void, Never>?
    private var talismanObserveTask: Task<Void, Never>?

    private var filteredArmor: [RiseSetArmor] = []
    private var filteredDecorations: [RiseSetDecoration] = []
    private var filteredRampageDecorations: [RiseSetRampageDecoration] = []

    // Header
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let clearButton = NSButton(title: String(localized: "Clear Slot", bundle: .module), target: nil, action: nil)

    // Armor & Decoration shared search
    private let searchField = NSSearchField()
    private let armorFilterStack = NSStackView()
    private let rankPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let genderPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let skillPopUp = NSPopUpButton(frame: .zero, pullsDown: false)

    // Table for Armor / Decoration / Rampage Decoration
    private let tableScrollView = NSScrollView()
    private let tableView = NSTableView()

    // Talisman mode UI
    private let talismanContainer = NSView()
    private let talismanTableScroll = NSScrollView()
    private let talismanTableView = NSTableView()
    private let manageTalismansButton = NSButton(title: String(localized: "My Talisman…", bundle: .module), target: nil, action: nil)
    private let customSlotPopUps = [
        NSPopUpButton(frame: .zero, pullsDown: false),
        NSPopUpButton(frame: .zero, pullsDown: false),
        NSPopUpButton(frame: .zero, pullsDown: false),
    ]
    private let customSkill1PopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let customSkill1Field = NSTextField()
    private let customSkill1Stepper = NSStepper()
    private let customSkill2PopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let customSkill2Field = NSTextField()
    private let customSkill2Stepper = NSStepper()
    private let applyCustomButton = NSButton(title: String(localized: "Apply Custom", bundle: .module), target: nil, action: nil)
    private let removeTalismanButton = NSButton(title: String(localized: "Remove Talisman", bundle: .module), target: nil, action: nil)

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
        updateModeVisibility()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        let settings = appContext.settings

        observeTask = observeChanges({
            PickerObservation(language: settings.gameLanguage, sortByName: settings.sortsFilterOptionsByName)
        }) { [weak self] _ in
            self?.reloadCatalogsIfNeeded(force: true)
        }
        talismanObserveTask = observeChanges({
            RiseTalismanStore.shared.talismans
        }) { [weak self] _ in
            self?.talismanTableView.reloadData()
        }
        reloadCatalogsIfNeeded(force: false)
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observeTask?.cancel()
        observeTask = nil
        talismanObserveTask?.cancel()
        talismanObserveTask = nil
        loadTask?.cancel()
        loadTask = nil
    }

    func setTarget(_ newTarget: RiseArmorSetPickerTarget, currentTalisman: RiseTalisman? = nil) {
        let modeChanged = switch (target, newTarget) {
        case (.armor, .armor), (.decoration, .decoration), (.rampageDecoration, .rampageDecoration), (.talisman, .talisman): false
        default: true
        }
        target = newTarget
        if modeChanged {
            searchField.stringValue = ""
            skillPopUp.selectItem(at: 0)
        }
        if case .talisman = newTarget, let currentTalisman {
            populateCustomTalisman(currentTalisman)
        }
        updateHeader()
        updateModeVisibility()
        applyFilters()
    }

    // MARK: - UI Setup

    private func configureUI() {
        titleLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        subtitleLabel.font = .systemFont(ofSize: 11)
        subtitleLabel.textColor = .secondaryLabelColor

        clearButton.bezelStyle = .rounded
        clearButton.controlSize = .small
        clearButton.target = self
        clearButton.action = #selector(clearPressed(_:))

        let headerTextStack = NSStackView(views: [titleLabel, subtitleLabel])
        headerTextStack.orientation = .vertical
        headerTextStack.alignment = .leading
        headerTextStack.spacing = 2

        let headerRow = NSStackView(views: [headerTextStack, NSView(), clearButton])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY

        searchField.placeholderString = String(localized: "Search", bundle: .module)
        searchField.target = self
        searchField.action = #selector(filterChanged(_:))
        searchField.sendsSearchStringImmediately = true

        rankPopUp.controlSize = .small
        rankPopUp.addItems(withTitles: [
            String(localized: "All Ranks", bundle: .module),
            String(localized: "Low Rank", bundle: .module),
            String(localized: "High Rank", bundle: .module),
            String(localized: "Master Rank", bundle: .module),
        ])
        rankPopUp.target = self
        rankPopUp.action = #selector(filterChanged(_:))

        genderPopUp.controlSize = .small
        genderPopUp.addItems(withTitles: [
            String(localized: "All Genders", bundle: .module),
            String(localized: "Male", bundle: .module),
            String(localized: "Female", bundle: .module),
        ])
        genderPopUp.target = self
        genderPopUp.action = #selector(filterChanged(_:))

        skillPopUp.controlSize = .small
        skillPopUp.target = self
        skillPopUp.action = #selector(filterChanged(_:))

        armorFilterStack.orientation = .horizontal
        armorFilterStack.spacing = 6
        armorFilterStack.addArrangedSubview(rankPopUp)
        armorFilterStack.addArrangedSubview(genderPopUp)

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Item"))
        col.resizingMask = .autoresizingMask
        tableView.addTableColumn(col)
        tableView.headerView = nil
        tableView.rowHeight = 38
        tableView.style = .inset
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(tableDoubleClicked(_:))
        tableScrollView.documentView = tableView
        tableScrollView.hasVerticalScroller = true
        tableScrollView.drawsBackground = false

        configureTalismanUI()

        let topControls = NSStackView(views: [headerRow, searchField, armorFilterStack, skillPopUp])
        topControls.orientation = .vertical
        topControls.alignment = .leading
        topControls.spacing = 8
        topControls.translatesAutoresizingMaskIntoConstraints = false

        tableScrollView.translatesAutoresizingMaskIntoConstraints = false
        talismanContainer.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(topControls)
        view.addSubview(tableScrollView)
        view.addSubview(talismanContainer)

        NSLayoutConstraint.activate([
            topControls.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            topControls.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            topControls.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            headerRow.widthAnchor.constraint(equalTo: topControls.widthAnchor),
            searchField.widthAnchor.constraint(equalTo: topControls.widthAnchor),
            skillPopUp.widthAnchor.constraint(equalTo: topControls.widthAnchor),

            tableScrollView.topAnchor.constraint(equalTo: topControls.bottomAnchor, constant: 8),
            tableScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            talismanContainer.topAnchor.constraint(equalTo: topControls.bottomAnchor, constant: 8),
            talismanContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            talismanContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            talismanContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        updateHeader()
    }

    private func configureTalismanUI() {
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Talisman"))
        col.resizingMask = .autoresizingMask
        talismanTableView.addTableColumn(col)
        talismanTableView.headerView = nil
        talismanTableView.rowHeight = 38
        talismanTableView.style = .inset
        talismanTableView.usesAlternatingRowBackgroundColors = true
        talismanTableView.dataSource = self
        talismanTableView.delegate = self
        talismanTableView.target = self
        talismanTableView.doubleAction = #selector(talismanDoubleClicked(_:))
        talismanTableScroll.documentView = talismanTableView
        talismanTableScroll.hasVerticalScroller = true
        talismanTableScroll.drawsBackground = false

        let savedHeader = NSTextField(labelWithString: String(localized: "My Talismans", bundle: .module))
        savedHeader.font = .systemFont(ofSize: 12, weight: .semibold)
        manageTalismansButton.bezelStyle = .rounded
        manageTalismansButton.controlSize = .small
        manageTalismansButton.target = self
        manageTalismansButton.action = #selector(manageTalismansPressed(_:))

        let savedHeaderRow = NSStackView(views: [savedHeader, NSView(), manageTalismansButton])
        savedHeaderRow.orientation = .horizontal
        savedHeaderRow.alignment = .centerY

        let customHeader = NSTextField(labelWithString: String(localized: "Custom Talisman", bundle: .module))
        customHeader.font = .systemFont(ofSize: 12, weight: .semibold)

        for popUp in customSlotPopUps {
            popUp.controlSize = .small
            for level in RiseTalisman.slotLevelRange {
                let item = NSMenuItem(title: level == 0 ? "–" : "Lv\(level)", action: nil, keyEquivalent: "")
                item.tag = level
                popUp.menu?.addItem(item)
            }
        }
        customSlotPopUps[0].selectItem(withTag: 2)

        configureLevelField(customSkill1Field, stepper: customSkill1Stepper, initial: 2)
        configureLevelField(customSkill2Field, stepper: customSkill2Stepper, initial: 0)

        customSkill1PopUp.controlSize = .small
        customSkill2PopUp.controlSize = .small

        let skill1Row = NSStackView(views: [customSkill1PopUp, customSkill1Field, customSkill1Stepper])
        skill1Row.orientation = .horizontal
        skill1Row.spacing = 6

        let skill2Row = NSStackView(views: [customSkill2PopUp, customSkill2Field, customSkill2Stepper])
        skill2Row.orientation = .horizontal
        skill2Row.spacing = 6

        let slotRow = NSStackView(views: [
            NSTextField(labelWithString: String(localized: "Slot", table: "Dex")),
        ] + customSlotPopUps + [NSView()])
        slotRow.orientation = .horizontal
        slotRow.spacing = 6

        applyCustomButton.bezelStyle = .rounded
        applyCustomButton.keyEquivalent = "\r"
        applyCustomButton.target = self
        applyCustomButton.action = #selector(applyCustomTalismanPressed(_:))

        removeTalismanButton.bezelStyle = .rounded
        removeTalismanButton.target = self
        removeTalismanButton.action = #selector(removeTalismanPressed(_:))

        let buttonRow = NSStackView(views: [removeTalismanButton, NSView(), applyCustomButton])
        buttonRow.orientation = .horizontal

        let customBox = NSStackView(views: [customHeader, slotRow, skill1Row, skill2Row, buttonRow])
        customBox.orientation = .vertical
        customBox.alignment = .leading
        customBox.spacing = 8
        customBox.translatesAutoresizingMaskIntoConstraints = false

        savedHeaderRow.translatesAutoresizingMaskIntoConstraints = false
        talismanTableScroll.translatesAutoresizingMaskIntoConstraints = false

        talismanContainer.addSubview(savedHeaderRow)
        talismanContainer.addSubview(talismanTableScroll)
        talismanContainer.addSubview(customBox)

        NSLayoutConstraint.activate([
            savedHeaderRow.topAnchor.constraint(equalTo: talismanContainer.topAnchor, constant: 4),
            savedHeaderRow.leadingAnchor.constraint(equalTo: talismanContainer.leadingAnchor, constant: 12),
            savedHeaderRow.trailingAnchor.constraint(equalTo: talismanContainer.trailingAnchor, constant: -12),

            talismanTableScroll.topAnchor.constraint(equalTo: savedHeaderRow.bottomAnchor, constant: 6),
            talismanTableScroll.leadingAnchor.constraint(equalTo: talismanContainer.leadingAnchor),
            talismanTableScroll.trailingAnchor.constraint(equalTo: talismanContainer.trailingAnchor),
            talismanTableScroll.bottomAnchor.constraint(equalTo: customBox.topAnchor, constant: -12),

            customBox.leadingAnchor.constraint(equalTo: talismanContainer.leadingAnchor, constant: 12),
            customBox.trailingAnchor.constraint(equalTo: talismanContainer.trailingAnchor, constant: -12),
            customBox.bottomAnchor.constraint(equalTo: talismanContainer.bottomAnchor, constant: -12),
            skill1Row.widthAnchor.constraint(equalTo: customBox.widthAnchor),
            skill2Row.widthAnchor.constraint(equalTo: customBox.widthAnchor),
            buttonRow.widthAnchor.constraint(equalTo: customBox.widthAnchor),
            customSkill1Field.widthAnchor.constraint(equalToConstant: 42),
            customSkill2Field.widthAnchor.constraint(equalToConstant: 42),
        ])
    }

    private func configureLevelField(_ field: NSTextField, stepper: NSStepper, initial: Int) {
        field.controlSize = .small
        field.alignment = .right
        field.integerValue = initial
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.minimum = 0
        formatter.maximum = 7
        field.formatter = formatter
        field.target = self
        field.action = #selector(levelFieldChanged(_:))

        stepper.controlSize = .small
        stepper.minValue = 0
        stepper.maxValue = 7
        stepper.integerValue = initial
        stepper.target = self
        stepper.action = #selector(stepperChanged(_:))
    }

    private func updateHeader() {
        switch target {
        case .armor(let part):
            titleLabel.stringValue = String(localized: "Select \(part.title)", bundle: .module)
            subtitleLabel.stringValue = String(localized: "Double-click an armor piece to equip it.", bundle: .module)
            clearButton.isHidden = false
        case .decoration(_, _, let maxSlotLevel):
            titleLabel.stringValue = String(localized: "Select Decoration", bundle: .module)
            subtitleLabel.stringValue = String(localized: "Fits Lv\(maxSlotLevel) slot or smaller", bundle: .module)
            clearButton.isHidden = false
        case .rampageDecoration(let maxSlotLevel):
            titleLabel.stringValue = String(localized: "Select Rampage Decoration", bundle: .module)
            subtitleLabel.stringValue = String(localized: "Fits Rampage Lv\(maxSlotLevel) slot or smaller", bundle: .module)
            clearButton.isHidden = false
        case .talisman:
            titleLabel.stringValue = String(localized: "Select Talisman", bundle: .module)
            subtitleLabel.stringValue = String(localized: "Choose a saved talisman or enter custom skills and slots.", bundle: .module)
            clearButton.isHidden = true
        }
    }

    private func updateModeVisibility() {
        switch target {
        case .armor:
            searchField.isHidden = false
            armorFilterStack.isHidden = false
            skillPopUp.isHidden = false
            tableScrollView.isHidden = false
            talismanContainer.isHidden = true
        case .decoration:
            searchField.isHidden = false
            armorFilterStack.isHidden = true
            skillPopUp.isHidden = false
            tableScrollView.isHidden = false
            talismanContainer.isHidden = true
        case .rampageDecoration:
            searchField.isHidden = false
            armorFilterStack.isHidden = true
            skillPopUp.isHidden = true
            tableScrollView.isHidden = false
            talismanContainer.isHidden = true
        case .talisman:
            searchField.isHidden = true
            armorFilterStack.isHidden = true
            skillPopUp.isHidden = true
            tableScrollView.isHidden = true
            talismanContainer.isHidden = false
        }
    }

    // MARK: - Catalog Loading

    private func reloadCatalogsIfNeeded(force: Bool) {
        let language = appContext.settings.gameLanguage
        if !force && loadedLanguage == language { return }
        loadedLanguage = language
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            guard case .success(let database) = self.appContext.database else { return }
            do {
                async let armor = RiseSetArmorQueries.all(in: database, language: language, hasRankColumn: RiseSetToolsConfiguration.current.supportsMasterRank)
                async let decorations = RiseSetDecorationQueries.all(in: database, language: language)
                async let rampageDecorations: [RiseSetRampageDecoration] = RiseSetToolsConfiguration.current.supportsRampageDecorations ? try await RiseSetRampageDecorationQueries.all(in: database, language: language) : []
                async let trees = TalismanSkillTreeQuery.all(in: database, language: language)
                let (loadedArmor, loadedDecorations, loadedRampage, loadedTrees) = try await (armor, decorations, rampageDecorations, trees)
                guard !Task.isCancelled else { return }
                self.allArmor = loadedArmor
                self.allDecorations = loadedDecorations
                self.allRampageDecorations = loadedRampage
                self.skillTreeOptions = loadedTrees
                self.rebuildSkillPopUps()
                self.applyFilters()
                self.talismanTableView.reloadData()
            } catch {
                // Keep previous data on cancellation or transient error.
            }
        }
    }

    private func rebuildSkillPopUps() {
        let sortedTrees = appContext.settings.sortsFilterOptionsByName
            ? skillTreeOptions.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            : skillTreeOptions

        let prevFilterTag = skillPopUp.selectedItem?.tag ?? 0
        skillPopUp.removeAllItems()
        let allItem = NSMenuItem(title: String(localized: "All Skills", bundle: .module), action: nil, keyEquivalent: "")
        allItem.tag = 0
        skillPopUp.menu?.addItem(allItem)
        for option in sortedTrees {
            let item = NSMenuItem(title: option.name, action: nil, keyEquivalent: "")
            item.tag = option.id
            skillPopUp.menu?.addItem(item)
        }
        if let idx = skillPopUp.menu?.items.firstIndex(where: { $0.tag == prevFilterTag }) {
            skillPopUp.selectItem(at: idx)
        }

        let prev1 = customSkill1PopUp.selectedItem?.tag ?? -1
        let prev2 = customSkill2PopUp.selectedItem?.tag ?? -1
        for popUp in [customSkill1PopUp, customSkill2PopUp] {
            popUp.removeAllItems()
            let none = NSMenuItem(title: "—", action: nil, keyEquivalent: "")
            none.tag = -1
            popUp.menu?.addItem(none)
            for option in sortedTrees {
                let item = NSMenuItem(title: option.name, action: nil, keyEquivalent: "")
                item.tag = option.id
                popUp.menu?.addItem(item)
            }
        }
        if let idx1 = customSkill1PopUp.menu?.items.firstIndex(where: { $0.tag == prev1 }) {
            customSkill1PopUp.selectItem(at: idx1)
        } else if customSkill1PopUp.numberOfItems > 1 {
            customSkill1PopUp.selectItem(at: 1)
        }
        if let idx2 = customSkill2PopUp.menu?.items.firstIndex(where: { $0.tag == prev2 }) {
            customSkill2PopUp.selectItem(at: idx2)
        }
    }

    private func populateCustomTalisman(_ talisman: RiseTalisman) {
        let slots = talisman.slotLevels
        customSlotPopUps[0].selectItem(withTag: slots.slot1)
        customSlotPopUps[1].selectItem(withTag: slots.slot2)
        customSlotPopUps[2].selectItem(withTag: slots.slot3)

        if talisman.skillTree1ID > 0,
           let idx1 = customSkill1PopUp.menu?.items.firstIndex(where: { $0.tag == talisman.skillTree1ID }) {
            customSkill1PopUp.selectItem(at: idx1)
        } else {
            customSkill1PopUp.selectItem(at: 0)
        }
        customSkill1Field.integerValue = talisman.skillTree1Level
        customSkill1Stepper.integerValue = talisman.skillTree1Level

        if let tree2ID = talisman.skillTree2ID,
           let idx2 = customSkill2PopUp.menu?.items.firstIndex(where: { $0.tag == tree2ID }) {
            customSkill2PopUp.selectItem(at: idx2)
        } else {
            customSkill2PopUp.selectItem(at: 0)
        }
        customSkill2Field.integerValue = talisman.skillTree2Level
        customSkill2Stepper.integerValue = talisman.skillTree2Level
    }

    private func applyFilters() {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespaces)
        let selectedSkillID = skillPopUp.selectedItem?.tag ?? 0

        switch target {
        case .armor(let part):
            let rankIndex = rankPopUp.indexOfSelectedItem
            let genderIndex = genderPopUp.indexOfSelectedItem
            filteredArmor = allArmor.filter { armor in
                guard armor.part == part else { return false }
                if rankIndex > 0 && armor.rankID != rankIndex { return false }
                if genderIndex == 1 && armor.genderRestriction == 2 { return false }
                if genderIndex == 2 && armor.genderRestriction == 1 { return false }
                if selectedSkillID > 0 && !armor.skillTreeIDs.contains(selectedSkillID) { return false }
                if !query.isEmpty && !armor.name.localizedStandardContains(query) { return false }
                return true
            }
        case .decoration(_, _, let maxSlotLevel):
            filteredDecorations = allDecorations.filter { decoration in
                guard decoration.slot <= maxSlotLevel else { return false }
                if selectedSkillID > 0 && decoration.skillTreeID != selectedSkillID { return false }
                if !query.isEmpty {
                    let matchesName = decoration.name.localizedStandardContains(query)
                    let matchesSkill = decoration.skillTreeName.localizedStandardContains(query)
                    if !matchesName && !matchesSkill { return false }
                }
                return true
            }
        case .rampageDecoration(let maxSlotLevel):
            filteredRampageDecorations = allRampageDecorations.filter { decoration in
                guard decoration.slot <= maxSlotLevel else { return false }
                if !query.isEmpty {
                    let matchesName = decoration.name.localizedStandardContains(query)
                    let matchesSkill = decoration.rampageSkillName.localizedStandardContains(query)
                    if !matchesName && !matchesSkill { return false }
                }
                return true
            }
        case .talisman:
            break
        }
        tableView.reloadData()
    }

    // MARK: - Actions

    @objc private func filterChanged(_ sender: Any?) {
        applyFilters()
    }

    @objc private func clearPressed(_ sender: Any?) {
        switch target {
        case .armor(let part):
            onSelectArmor?(part, nil)
        case .decoration(let slot, let socketIndex, _):
            onSelectDecoration?(slot, socketIndex, nil)
        case .rampageDecoration:
            onSelectRampageDecoration?(nil)
        case .talisman:
            break
        }
    }

    @objc private func tableDoubleClicked(_ sender: Any?) {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        switch target {
        case .armor(let part):
            guard row < filteredArmor.count else { return }
            onSelectArmor?(part, filteredArmor[row])
        case .decoration(let slot, let socketIndex, _):
            guard row < filteredDecorations.count else { return }
            onSelectDecoration?(slot, socketIndex, filteredDecorations[row])
        case .rampageDecoration:
            guard row < filteredRampageDecorations.count else { return }
            onSelectRampageDecoration?(filteredRampageDecorations[row])
        case .talisman:
            break
        }
    }

    @objc private func talismanDoubleClicked(_ sender: Any?) {
        let row = talismanTableView.clickedRow
        let list = RiseTalismanStore.shared.talismans
        guard row >= 0 && row < list.count else { return }
        onSelectTalisman?(list[row])
    }

    @objc private func manageTalismansPressed(_ sender: Any?) {
        onManageTalismans?()
    }

    @objc private func levelFieldChanged(_ sender: NSTextField) {
        let clamped = min(max(sender.integerValue, 0), 7)
        sender.integerValue = clamped
        if sender === customSkill1Field {
            customSkill1Stepper.integerValue = clamped
        } else {
            customSkill2Stepper.integerValue = clamped
        }
    }

    @objc private func stepperChanged(_ sender: NSStepper) {
        if sender === customSkill1Stepper {
            customSkill1Field.integerValue = sender.integerValue
        } else {
            customSkill2Field.integerValue = sender.integerValue
        }
    }

    @objc private func applyCustomTalismanPressed(_ sender: Any?) {
        let s1 = customSkill1PopUp.selectedItem?.tag ?? -1
        let l1 = s1 > 0 ? max(1, customSkill1Field.integerValue) : 0
        let s2 = customSkill2PopUp.selectedItem?.tag ?? -1
        let l2 = s2 > 0 ? max(1, customSkill2Field.integerValue) : 0
        let slot1 = customSlotPopUps[0].selectedTag()
        let slot2 = customSlotPopUps[1].selectedTag()
        let slot3 = customSlotPopUps[2].selectedTag()

        if s1 <= 0 && s2 <= 0 && slot1 == 0 && slot2 == 0 && slot3 == 0 {
            onSelectTalisman?(nil)
            return
        }

        let tree1ID = s1 > 0 ? s1 : (s2 > 0 ? s2 : 0)
        let tree1Lv = s1 > 0 ? l1 : (s2 > 0 ? l2 : 0)
        let tree2ID: Int? = (s1 > 0 && s2 > 0 && s2 != s1) ? s2 : nil
        let tree2Lv = tree2ID != nil ? l2 : 0

        let custom = RiseTalisman(
            rarity: 10,
            slot1: slot1,
            slot2: slot2,
            slot3: slot3,
            skillTree1ID: tree1ID,
            skillTree1Level: tree1Lv,
            skillTree2ID: tree2ID,
            skillTree2Level: tree2Lv
        )
        onSelectTalisman?(custom)
    }

    @objc private func removeTalismanPressed(_ sender: Any?) {
        onSelectTalisman?(nil)
    }

    private func skillName(for id: Int) -> String {
        skillTreeOptions.first(where: { $0.id == id })?.name ?? "—"
    }
}

// MARK: - NSTableViewDataSource & NSTableViewDelegate

extension RiseArmorSetPickerViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        if tableView === talismanTableView {
            return RiseTalismanStore.shared.talismans.count
        }
        switch target {
        case .armor: return filteredArmor.count
        case .decoration: return filteredDecorations.count
        case .rampageDecoration: return filteredRampageDecorations.count
        case .talisman: return 0
        }
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("PickerCell")
        let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? PickerItemCellView) ?? {
            let v = PickerItemCellView()
            v.identifier = id
            return v
        }()

        if tableView === talismanTableView {
            let talisman = RiseTalismanStore.shared.talismans[row]
            var parts: [String] = []
            if talisman.skillTree1ID > 0 {
                parts.append("\(skillName(for: talisman.skillTree1ID)) Lv\(talisman.skillTree1Level)")
            }
            if let tree2ID = talisman.skillTree2ID, tree2ID > 0 {
                parts.append("\(skillName(for: tree2ID)) Lv\(talisman.skillTree2Level)")
            }
            let title = parts.isEmpty ? String(localized: "Slots-Only Talisman", bundle: .module) : parts.joined(separator: " · ")
            let subtitle = "\(talisman.slotLevels.text) · \(String(localized: "Rare", table: "Dex")) \(talisman.rarity)"
            cell.configure(iconName: talisman.iconName, title: title, subtitle: subtitle)
            return cell
        }

        switch target {
        case .armor:
            let armor = filteredArmor[row]
            let subtitle = String(localized: "Def \(armor.defense)–\(armor.maxDefense) · \(armor.slotLevels.text)", bundle: .module)
            cell.configure(iconName: armor.iconName, title: armor.name, subtitle: subtitle)
        case .decoration:
            let decoration = filteredDecorations[row]
            let subtitle = "\(decoration.slotText) · \(decoration.skillTreeName) +\(decoration.skillLevel)"
            cell.configure(iconName: decoration.iconName, title: decoration.name, subtitle: subtitle)
        case .rampageDecoration:
            let decoration = filteredRampageDecorations[row]
            let subtitle = "\(decoration.slotText) · \(decoration.rampageSkillName)"
            cell.configure(iconName: decoration.iconName, title: decoration.name, subtitle: subtitle)
        case .talisman:
            break
        }
        return cell
    }
}

private final class PickerItemCellView: NSTableCellView {
    private let iconView = PixelImageView()
    private let titleField = NSTextField(labelWithString: "")
    private let subtitleField = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        titleField.font = .systemFont(ofSize: 12, weight: .medium)
        titleField.lineBreakMode = .byTruncatingTail
        subtitleField.font = .systemFont(ofSize: 11)
        subtitleField.textColor = .secondaryLabelColor
        subtitleField.lineBreakMode = .byTruncatingTail

        let textStack = NSStackView(views: [titleField, subtitleField])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 1

        let row = NSStackView(views: [iconView, textStack])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false

        addSubview(row)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(iconName: String, title: String, subtitle: String) {
        iconView.image = NSImage(named: iconName)
        titleField.stringValue = title
        subtitleField.stringValue = subtitle
    }
}

nonisolated private struct PickerObservation: Equatable, Sendable {
    let language: GameLanguage
    let sortByName: Bool
}
