//
//  MHArmorSetPickerViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import Observation

/// What the right-hand picker panel of an `ArmorSetWindowController` is currently choosing.
enum MHArmorSetPickerTarget: Equatable {
    case armor(ArmorPart)
    case decoration(slot: MHEquipmentSlot, replacingIndex: Int?, maxSlots: Int)
    case talisman
}

/// Collapsible right-hand picker panel inside the Armor Set Builder document window.
/// Switches automatically between Armor, Decoration, and Talisman selection modes.
final class MHArmorSetPickerViewController: NSViewController {
    private let appContext: DexAppContext

    var onSelectArmor: ((ArmorPart, MHSetArmor?) -> Void)?
    var onSelectDecoration: ((MHEquipmentSlot, Int?, MHSetDecoration) -> Void)?
    var onSelectTalisman: ((MHTalisman?) -> Void)?
    var onManageTalismans: (() -> Void)?

    private var target: MHArmorSetPickerTarget = .armor(.head)

    // Catalog caches (reloaded when gameLanguage changes).
    private var allArmor: [MHSetArmor] = []
    private var allDecorations: [MHSetDecoration] = []
    private var skillTreeOptions: [MHTalismanSkillTreeOption] = []
    private var loadedLanguage: GameLanguage?
    private var loadTask: Task<Void, Never>?
    private var observeTask: Task<Void, Never>?
    private var talismanObserveTask: Task<Void, Never>?

    // Filtered data
    private var filteredArmor: [MHSetArmor] = []
    private var filteredDecorations: [MHSetDecoration] = []

    // Header
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")

    // Armor & Decoration shared search
    private let searchField = NSSearchField()
    private let armorFilterStack = NSStackView()
    private let classPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let genderPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let skillPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let clearButton = NSButton(title: String(localized: "Clear Slot", bundle: .module), target: nil, action: nil)

    // Table for Armor / Decoration
    private let tableScrollView = NSScrollView()
    private let tableView = NSTableView()

    // Talisman mode UI
    private let talismanContainer = NSView()
    private let talismanTableScroll = NSScrollView()
    private let talismanTableView = NSTableView()
    private let manageTalismansButton = NSButton(title: String(localized: "My Talisman…", bundle: .module), target: nil, action: nil)
    private let customSlotControl = NSSegmentedControl(labels: ["0", "1", "2", "3"], trackingMode: .selectOne, target: nil, action: nil)
    private let customSkill1PopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let customSkill1Field = NSTextField()
    private let customSkill1Stepper = NSStepper()
    private let customSkill2PopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let customSkill2Field = NSTextField()
    private let customSkill2Stepper = NSStepper()
    private let applyCustomButton = NSButton(title: String(localized: "Apply Custom", bundle: .module), target: nil, action: nil)
    private let removeTalismanButton = NSButton(title: String(localized: "Remove Talisman", bundle: .module), target: nil, action: nil)

    init(appContext: DexAppContext = .current) {
        self.appContext = appContext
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
            MHTalismanStore.shared.talismans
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

    func setTarget(_ newTarget: MHArmorSetPickerTarget, currentTalisman: MHTalisman? = nil) {
        let modeChanged = switch (target, newTarget) {
        case (.armor, .armor), (.decoration, .decoration), (.talisman, .talisman): false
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

        classPopUp.controlSize = .small
        classPopUp.addItems(withTitles: [
            String(localized: "All Classes", bundle: .module),
            String(localized: "Blademaster", bundle: .module),
            String(localized: "Gunner", bundle: .module),
        ])
        classPopUp.target = self
        classPopUp.action = #selector(filterChanged(_:))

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
        armorFilterStack.addArrangedSubview(classPopUp)
        armorFilterStack.addArrangedSubview(genderPopUp)

        // Table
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
        talismanTableView.rowHeight = 36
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

        customSlotControl.selectedSegment = 3
        customSlotControl.controlSize = .small

        configurePointField(customSkill1Field, stepper: customSkill1Stepper, initial: 5)
        configurePointField(customSkill2Field, stepper: customSkill2Stepper, initial: 0)

        customSkill1PopUp.controlSize = .small
        customSkill2PopUp.controlSize = .small

        let skill1Row = NSStackView(views: [customSkill1PopUp, customSkill1Field, customSkill1Stepper])
        skill1Row.orientation = .horizontal
        skill1Row.spacing = 6

        let skill2Row = NSStackView(views: [customSkill2PopUp, customSkill2Field, customSkill2Stepper])
        skill2Row.orientation = .horizontal
        skill2Row.spacing = 6

        let slotRow = NSStackView(views: [
            NSTextField(labelWithString: String(localized: "Slot", bundle: .module)),
            customSlotControl,
            NSView(),
        ])
        slotRow.orientation = .horizontal
        slotRow.spacing = 8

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

    private func configurePointField(_ field: NSTextField, stepper: NSStepper, initial: Int) {
        field.controlSize = .small
        field.alignment = .right
        field.integerValue = initial
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.minimum = -10
        formatter.maximum = 14
        field.formatter = formatter
        field.target = self
        field.action = #selector(pointFieldChanged(_:))

        stepper.controlSize = .small
        stepper.minValue = -10
        stepper.maxValue = 14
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
        case .decoration(_, _, let maxSlots):
            titleLabel.stringValue = String(localized: "Select Decoration", bundle: .module)
            subtitleLabel.stringValue = String(localized: "Fits up to \(maxSlots) slots", bundle: .module)
            clearButton.isHidden = true
        case .talisman:
            titleLabel.stringValue = String(localized: "Select Talisman", bundle: .module)
            subtitleLabel.stringValue = String(localized: "Choose a saved talisman or enter custom points.", bundle: .module)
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
                let loadedArmor = try await MHSetArmorQueries.all(in: database, language: language)
                let loadedDecorations = try await MHSetDecorationQueries.all(in: database, language: language)
                let loadedTrees = try await MHTalismanQueries.skillTreeOptions(in: database, language: language)
                guard !Task.isCancelled else { return }
                self.allArmor = loadedArmor
                self.allDecorations = loadedDecorations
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

    private func populateCustomTalisman(_ talisman: MHTalisman) {
        customSlotControl.selectedSegment = min(max(talisman.slots, 0), 3)
        if let idx1 = customSkill1PopUp.menu?.items.firstIndex(where: { $0.tag == talisman.skillTree1ID }) {
            customSkill1PopUp.selectItem(at: idx1)
        }
        customSkill1Field.integerValue = talisman.skillTree1Points
        customSkill1Stepper.integerValue = talisman.skillTree1Points
        if let tree2ID = talisman.skillTree2ID,
           let idx2 = customSkill2PopUp.menu?.items.firstIndex(where: { $0.tag == tree2ID }) {
            customSkill2PopUp.selectItem(at: idx2)
        } else {
            customSkill2PopUp.selectItem(at: 0)
        }
        customSkill2Field.integerValue = talisman.skillTree2Points
        customSkill2Stepper.integerValue = talisman.skillTree2Points
    }

    private func applyFilters() {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespaces)
        let selectedSkillID = skillPopUp.selectedItem?.tag ?? 0

        switch target {
        case .armor(let part):
            let classIndex = classPopUp.indexOfSelectedItem
            let genderIndex = genderPopUp.indexOfSelectedItem
            filteredArmor = allArmor.filter { armor in
                guard armor.part == part else { return false }
                if classIndex == 1 && armor.classRestriction == 2 { return false }
                if classIndex == 2 && armor.classRestriction == 1 { return false }
                if genderIndex == 1 && armor.genderRestriction == 2 { return false }
                if genderIndex == 2 && armor.genderRestriction == 1 { return false }
                if selectedSkillID > 0 && !armor.skillTreeIDs.contains(selectedSkillID) { return false }
                if !query.isEmpty && !armor.name.localizedStandardContains(query) { return false }
                return true
            }
        case .decoration(_, _, let maxSlots):
            filteredDecorations = allDecorations.filter { jewel in
                guard jewel.slots <= maxSlots else { return false }
                if selectedSkillID > 0 && !jewel.skills.contains(where: { $0.treeID == selectedSkillID }) { return false }
                if !query.isEmpty {
                    let matchesName = jewel.displayName.localizedStandardContains(query)
                    let matchesSkill = jewel.skills.contains { $0.treeName.localizedStandardContains(query) }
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
        if case .armor(let part) = target {
            onSelectArmor?(part, nil)
        }
    }

    @objc private func tableDoubleClicked(_ sender: Any?) {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        switch target {
        case .armor(let part):
            guard row < filteredArmor.count else { return }
            onSelectArmor?(part, filteredArmor[row])
        case .decoration(let slot, let replacingIndex, _):
            guard row < filteredDecorations.count else { return }
            onSelectDecoration?(slot, replacingIndex, filteredDecorations[row])
        case .talisman:
            break
        }
    }

    @objc private func talismanDoubleClicked(_ sender: Any?) {
        let row = talismanTableView.clickedRow
        let list = MHTalismanStore.shared.talismans
        guard row >= 0 && row < list.count else { return }
        onSelectTalisman?(list[row])
    }

    @objc private func manageTalismansPressed(_ sender: Any?) {
        onManageTalismans?()
    }

    @objc private func pointFieldChanged(_ sender: NSTextField) {
        let clamped = min(max(sender.integerValue, -10), 14)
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
        let p1 = s1 > 0 ? customSkill1Field.integerValue : 0
        let s2 = customSkill2PopUp.selectedItem?.tag ?? -1
        let p2 = s2 > 0 ? customSkill2Field.integerValue : 0
        let slots = max(0, customSlotControl.selectedSegment)
        if s1 <= 0 && s2 <= 0 && slots == 0 {
            onSelectTalisman?(nil)
            return
        }
        let tree1ID = s1 > 0 ? s1 : s2
        let tree1Pt = s1 > 0 ? p1 : p2
        let tree2ID: Int? = (s1 > 0 && s2 > 0 && s2 != s1) ? s2 : nil
        let tree2Pt = tree2ID == nil ? 0 : p2
        let custom = MHTalisman(
            rarity: 10,
            slots: slots,
            skillTree1ID: tree1ID,
            skillTree1Points: tree1Pt,
            skillTree2ID: tree2ID,
            skillTree2Points: tree2Pt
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

extension MHArmorSetPickerViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        if tableView === talismanTableView {
            return MHTalismanStore.shared.talismans.count
        }
        switch target {
        case .armor: return filteredArmor.count
        case .decoration: return filteredDecorations.count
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
            let talisman = MHTalismanStore.shared.talismans[row]
            var parts: [String] = []
            if talisman.skillTree1ID > 0 {
                parts.append("\(skillName(for: talisman.skillTree1ID)) \(NumberText.signedOrDash(talisman.skillTree1Points))")
            }
            if let tree2ID = talisman.skillTree2ID, tree2ID > 0 {
                parts.append("\(skillName(for: tree2ID)) \(NumberText.signedOrDash(talisman.skillTree2Points))")
            }
            let title = parts.isEmpty ? String(localized: "Empty Talisman", bundle: .module) : parts.joined(separator: " · ")
            let subtitle = String(localized: "Slots: \(talisman.slots) · Rare \(talisman.rarity)", bundle: .module)
            cell.configure(iconName: talisman.iconName, title: title, subtitle: subtitle)
            return cell
        }

        switch target {
        case .armor:
            let armor = filteredArmor[row]
            let slotsText = String(repeating: "◯", count: armor.slots) + String(repeating: "–", count: max(0, 3 - armor.slots))
            let subtitle = String(localized: "Def \(armor.defense)–\(armor.maxDefense) · \(slotsText)", bundle: .module)
            cell.configure(iconName: armor.iconName, title: armor.name, subtitle: subtitle)
        case .decoration:
            let jewel = filteredDecorations[row]
            let skillsText = jewel.skills.map { "\($0.treeName) \(NumberText.signedOrDash($0.points))" }.joined(separator: " · ")
            let subtitle = String(localized: "\(jewel.slots) Slots · \(skillsText)", bundle: .module)
            cell.configure(iconName: jewel.iconName, title: jewel.displayName, subtitle: subtitle)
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
