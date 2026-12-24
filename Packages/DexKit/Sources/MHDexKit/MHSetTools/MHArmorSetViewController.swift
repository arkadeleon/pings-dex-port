//
//  MHArmorSetViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import Observation

/// Split view controller for an `.mh4gset` document window: equipment slots + live
/// skills/stats/materials on the left, and a collapsible picker panel on the right.
final class MHArmorSetSplitViewController: NSSplitViewController {
    let document: MHArmorSetDocument
    let mainViewController: MHArmorSetMainViewController
    let pickerViewController: MHArmorSetPickerViewController
    private var pickerItem: NSSplitViewItem!

    var isPickerCollapsed: Bool {
        pickerItem.isCollapsed
    }

    init(document: MHArmorSetDocument, appContext: DexAppContext = .current) {
        self.document = document
        self.mainViewController = MHArmorSetMainViewController(document: document, appContext: appContext)
        self.pickerViewController = MHArmorSetPickerViewController(appContext: appContext)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let mainItem = NSSplitViewItem(viewController: mainViewController)
        mainItem.minimumThickness = 600

        pickerItem = NSSplitViewItem(viewController: pickerViewController)
        pickerItem.minimumThickness = 320
        pickerItem.maximumThickness = 460
        pickerItem.canCollapse = true

        addSplitViewItem(mainItem)
        addSplitViewItem(pickerItem)

        splitView.autosaveName = "ArmorSetSplitView"

        mainViewController.onRequestPicker = { [weak self] target in
            guard let self else { return }
            self.pickerViewController.setTarget(target, currentTalisman: self.document.model.armorSet.talisman)
            if self.pickerItem.isCollapsed {
                self.pickerItem.animator().isCollapsed = false
            }
        }

        pickerViewController.onSelectArmor = { [weak self] part, armor in
            self?.applyArmor(armor, for: part)
        }
        pickerViewController.onSelectDecoration = { [weak self] slot, replacingIndex, decoration in
            self?.applyDecoration(decoration, in: slot, replacingIndex: replacingIndex)
        }
        pickerViewController.onSelectTalisman = { [weak self] talisman in
            self?.applyTalisman(talisman)
        }
        pickerViewController.onManageTalismans = {
            MHTalismanWindowController.shared.showWindow(nil)
        }
    }

    func togglePicker() {
        pickerItem.animator().isCollapsed.toggle()
    }

    // MARK: - Document Mutations

    private func applyArmor(_ armor: MHSetArmor?, for part: ArmorPart) {
        let actionName = armor != nil
            ? String(localized: "Equip \(armor!.name)", bundle: .module)
            : String(localized: "Clear \(part.title)", bundle: .module)
        let slot = MHEquipmentSlot(rawValue: part.rawValue)!
        document.updateSet(actionName: actionName) { set in
            set.setArmorID(armor?.id, for: part)
            let newCapacity = armor?.slots ?? 0
            set.setJewels(self.trimJewels(set.jewels(for: slot), toCapacity: newCapacity), for: slot)
        }
    }

    private func applyDecoration(_ decoration: MHSetDecoration, in slot: MHEquipmentSlot, replacingIndex: Int?) {
        let actionName = String(localized: "Socket \(decoration.displayName)", bundle: .module)
        document.updateSet(actionName: actionName) { set in
            var jewels = set.jewels(for: slot)
            if let index = replacingIndex, jewels.indices.contains(index) {
                jewels[index] = decoration.id
            } else {
                jewels.append(decoration.id)
            }
            let capacity = self.mainViewController.summary.totalSlots(for: slot, in: set)
            set.setJewels(self.trimJewels(jewels, toCapacity: capacity), for: slot)
        }
    }

    private func applyTalisman(_ talisman: MHTalisman?) {
        let actionName = talisman != nil
            ? String(localized: "Set Talisman", bundle: .module)
            : String(localized: "Remove Talisman", bundle: .module)
        document.updateSet(actionName: actionName) { set in
            set.talisman = talisman
            let capacity = talisman?.slots ?? 0
            set.setJewels(self.trimJewels(set.talismanJewels, toCapacity: capacity), for: .talisman)
        }
    }

    private func trimJewels(_ jewelIDs: [Int], toCapacity capacity: Int) -> [Int] {
        var remaining = max(0, capacity)
        var kept: [Int] = []
        for id in jewelIDs {
            let cost = mainViewController.summary.jewelsByID[id]?.slots ?? 1
            if cost <= remaining {
                kept.append(id)
                remaining -= cost
            }
        }
        return kept
    }
}

// MARK: - Left Main Pane

final class MHArmorSetMainViewController: NSViewController {
    private let document: MHArmorSetDocument
    private let appContext: DexAppContext

    var onRequestPicker: ((MHArmorSetPickerTarget) -> Void)?
    private(set) var summary: MHArmorSetSummary = .empty

    private var slotRows: [MHEquipmentSlot : EquipmentSlotRowView] = [:]
    private let detailTabs = NSSegmentedControl(
        labels: [
            String(localized: "Skill", bundle: .module),
            String(localized: "Stats", bundle: .module),
            String(localized: "Materials", bundle: .module),
        ],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let summaryLabel = NSTextField(labelWithString: "")

    private var skillsTable: ListTable<SkillBreakdownRow>!
    private var statsTable: ListTable<ArmorSetStatRow>!
    private var materialsTable: ListTable<ArmorSetMaterialRow>!
    private let tablesContainer = NSView()

    private var observeTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?

    init(document: MHArmorSetDocument, appContext: DexAppContext = .current) {
        self.document = document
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
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        let settings = appContext.settings

        observeTask = observeChanges({ [document] in
            SetObservation(set: document.model.armorSet, language: settings.gameLanguage)
        }) { [weak self] _ in
            self?.reloadSummary()
        }
        reloadSummary()
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observeTask?.cancel()
        observeTask = nil
        loadTask?.cancel()
        loadTask = nil
    }

    // MARK: - UI Setup

    private func configureUI() {
        let slotsStack = NSStackView()
        slotsStack.orientation = .vertical
        slotsStack.alignment = .leading
        slotsStack.spacing = 6
        slotsStack.translatesAutoresizingMaskIntoConstraints = false

        for slot in MHEquipmentSlot.allCases {
            let row = EquipmentSlotRowView(slot: slot)
            row.onSelectSlot = { [weak self] in
                self?.handleSlotClicked(slot)
            }
            row.onClearSlot = { [weak self] in
                self?.handleClearSlot(slot)
            }
            row.onWeaponSlotsChanged = { [weak self] newSlots in
                self?.handleWeaponSlotsChanged(newSlots)
            }
            row.onAddJewel = { [weak self] in
                guard let self else { return }
                let remaining = self.summary.remainingSlots(for: slot, in: self.document.model.armorSet)
                guard remaining > 0 else { return }
                self.onRequestPicker?(.decoration(slot: slot, replacingIndex: nil, maxSlots: remaining))
            }
            row.onReplaceJewel = { [weak self] index in
                guard let self else { return }
                let set = self.document.model.armorSet
                let currentID = set.jewels(for: slot)[index]
                let currentCost = self.summary.jewelsByID[currentID]?.slots ?? 1
                let maxSlots = self.summary.remainingSlots(for: slot, in: set) + currentCost
                self.onRequestPicker?(.decoration(slot: slot, replacingIndex: index, maxSlots: maxSlots))
            }
            row.onRemoveJewel = { [weak self] index in
                self?.handleRemoveJewel(at: index, in: slot)
            }
            slotRows[slot] = row
            slotsStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: slotsStack.widthAnchor).isActive = true
        }

        detailTabs.selectedSegment = 0
        detailTabs.target = self
        detailTabs.action = #selector(tabChanged(_:))

        summaryLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        summaryLabel.textColor = .secondaryLabelColor
        summaryLabel.alignment = .right

        let tabBar = NSStackView(views: [detailTabs, NSView(), summaryLabel])
        tabBar.orientation = .horizontal
        tabBar.alignment = .centerY
        tabBar.translatesAutoresizingMaskIntoConstraints = false

        configureTables()

        tablesContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(slotsStack)
        view.addSubview(tabBar)
        view.addSubview(tablesContainer)

        NSLayoutConstraint.activate([
            slotsStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            slotsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            slotsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tabBar.topAnchor.constraint(equalTo: slotsStack.bottomAnchor, constant: 14),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tablesContainer.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 8),
            tablesContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tablesContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tablesContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        updateVisibleTable()
    }

    private func configureTables() {
        let slotTitles = [
            String(localized: "Wpn", bundle: .module),
            String(localized: "Head", bundle: .module),
            String(localized: "Body", bundle: .module),
            String(localized: "Arms", bundle: .module),
            String(localized: "Waist", bundle: .module),
            String(localized: "Legs", bundle: .module),
            String(localized: "Charm", bundle: .module),
        ]

        var skillCols: [TableColumnSpec<SkillBreakdownRow>] = [
            .text("Tree", title: String(localized: "Skill Tree", bundle: .module), width: 116, isHideable: false) { $0.breakdown.treeName },
        ]
        for (i, title) in slotTitles.enumerated() {
            var col = TableColumnSpec<SkillBreakdownRow>.formattedNumber(
                "Pt\(i)",
                title: title,
                width: 40,
                value: { Double($0.breakdown.slotPoints[i]) },
                text: { NumberText.signedOrDash($0.breakdown.slotPoints[i]) }
            )
            col.minWidth = 34
            skillCols.append(col)
        }
        var totalCol = TableColumnSpec<SkillBreakdownRow>.formattedNumber(
            "Total",
            title: String(localized: "Total", bundle: .module),
            width: 46,
            value: { Double($0.breakdown.total) },
            text: { NumberText.signedOrDash($0.breakdown.total) }
        )
        totalCol.style = { row in
            guard let skill = row.breakdown.activatedSkill else { return nil }
            return TableCellStyle(textColor: skill.points < 0 ? DexColor(210, 50, 50) : DexColor(30, 145, 50), isBold: true)
        }
        skillCols.append(totalCol)

        var activeCol = TableColumnSpec<SkillBreakdownRow>.text("Skill", title: String(localized: "Skill", bundle: .module), width: 120) {
            $0.breakdown.activatedSkill?.name ?? "–"
        }
        activeCol.style = totalCol.style
        skillCols.append(activeCol)

        skillsTable = ListTable(autosaveName: "ArmorSetSkillsTable", columns: skillCols, id: \.id)
        skillsTable.linkAction = { [appContext] row, colID in
            guard colID == "Tree" else { return nil }
            return {
                appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.skillModuleID, entryID: row.id))
            }
        }
        skillsTable.tableView.onOpen = { [weak self] _ in
            guard let self, let row = self.skillsTable.selectedRow else { return }
            self.appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.skillModuleID, entryID: row.id))
        }

        // Stats table
        var statCols: [TableColumnSpec<ArmorSetStatRow>] = [
            .text("Part", title: String(localized: "Part", bundle: .module), width: 54) { $0.partTitle },
            TableColumnSpec(
                id: "Armor",
                title: String(localized: "Armor", bundle: .module),
                width: 152,
                minWidth: 100,
                isHideable: false,
                cell: { row in
                    if let icon = row.iconName {
                        return .icon(icon, text: row.armorName)
                    }
                    return .text(row.armorName)
                },
                areInIncreasingOrder: nil,
                style: { $0.isTotal ? TableCellStyle(isBold: true) : nil }
            ),
            .number("Def", title: String(localized: "Def.", bundle: .module), width: 48) { $0.defense },
            .number("MaxDef", title: String(localized: "Max Def.", bundle: .module), width: 58) { $0.maxDefense },
        ]
        for (i, icon) in ResistanceShade.iconNames.enumerated() {
            var resCol = TableColumnSpec<ArmorSetStatRow>.formattedNumber(
                "Res\(i)",
                title: ResistanceShade.titles[i],
                width: 36,
                value: { Double($0.resistances[i]) },
                text: { NumberText.signedOrDash($0.resistances[i]) }
            )
            resCol.minWidth = 32
            resCol.headerIcon = icon
            resCol.style = { row in
                if row.isTotal { return TableCellStyle(isBold: true) }
                return ResistanceShade.style(for: row.resistances[i])
            }
            statCols.append(resCol)
        }
        statsTable = ListTable(autosaveName: "ArmorSetStatsTable", columns: statCols, id: \.id)
        statsTable.linkAction = { [appContext] row, colID in
            guard colID == "Armor", let armorID = row.armorID else { return nil }
            return {
                appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.armorModuleID, entryID: armorID))
            }
        }
        statsTable.tableView.onOpen = { [weak self] _ in
            guard let self, let row = self.statsTable.selectedRow, let armorID = row.armorID else { return }
            self.appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.armorModuleID, entryID: armorID))
        }

        // Materials table
        let materialCols: [TableColumnSpec<ArmorSetMaterialRow>] = [
            .text("Item", title: String(localized: "Item", bundle: .module), width: 240, isHideable: false, icon: \.material.iconName) { $0.material.itemName },
            .number("Qty", title: String(localized: "Qty", bundle: .module), width: 70) { $0.material.quantity },
        ]
        materialsTable = ListTable(autosaveName: "ArmorSetMaterialsTable", columns: materialCols, id: \.id)
        materialsTable.linkAction = { [appContext] row, colID in
            guard colID == "Item" else { return nil }
            return {
                appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.itemModuleID, entryID: row.id))
            }
        }
        materialsTable.tableView.onOpen = { [weak self] _ in
            guard let self, let row = self.materialsTable.selectedRow else { return }
            self.appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.itemModuleID, entryID: row.id))
        }

        for scroll in [skillsTable.scrollView, statsTable.scrollView, materialsTable.scrollView] {
            scroll.translatesAutoresizingMaskIntoConstraints = false
            tablesContainer.addSubview(scroll)
            NSLayoutConstraint.activate([
                scroll.topAnchor.constraint(equalTo: tablesContainer.topAnchor),
                scroll.bottomAnchor.constraint(equalTo: tablesContainer.bottomAnchor),
                scroll.leadingAnchor.constraint(equalTo: tablesContainer.leadingAnchor),
                scroll.trailingAnchor.constraint(equalTo: tablesContainer.trailingAnchor),
            ])
        }
    }

    // MARK: - Reload & Refresh

    private func reloadSummary() {
        let currentSet = document.model.armorSet
        let language = appContext.settings.gameLanguage
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            guard case .success(let database) = self.appContext.database else { return }
            do {
                let loaded = try await MHArmorSetSummaryQueries.load(for: currentSet, in: database, language: language, rules: MHSetToolsConfiguration.current.skillRules)
                guard !Task.isCancelled else { return }
                self.summary = loaded
                self.applySummaryToUI(set: currentSet, summary: loaded)
            } catch {
                // Keep previous state on cancellation.
            }
        }
    }

    private func applySummaryToUI(set: MHArmorSet, summary: MHArmorSetSummary) {
        for slot in MHEquipmentSlot.allCases {
            slotRows[slot]?.update(set: set, summary: summary)
        }

        skillsTable.setRows(summary.skillBreakdowns.map { SkillBreakdownRow(breakdown: $0) })

        var statRows: [ArmorSetStatRow] = ArmorPart.allCases.map { part in
            if let armor = summary.armorByPart[part] {
                return ArmorSetStatRow(
                    id: part.rawValue,
                    partTitle: part.title,
                    armorID: armor.id,
                    iconName: armor.iconName,
                    armorName: armor.name,
                    defense: armor.defense,
                    maxDefense: armor.maxDefense,
                    resistances: armor.resistances,
                    isTotal: false
                )
            } else {
                return ArmorSetStatRow(
                    id: part.rawValue,
                    partTitle: part.title,
                    armorID: nil,
                    iconName: nil,
                    armorName: "–",
                    defense: 0,
                    maxDefense: 0,
                    resistances: Array(repeating: 0, count: 5),
                    isTotal: false
                )
            }
        }
        statRows.append(ArmorSetStatRow(
            id: 99,
            partTitle: String(localized: "Total", bundle: .module),
            armorID: nil,
            iconName: nil,
            armorName: "",
            defense: summary.defenseTotal,
            maxDefense: summary.maxDefenseTotal,
            resistances: summary.resistancesTotal,
            isTotal: true
        ))
        statsTable.setRows(statRows)

        materialsTable.setRows(summary.materials.map { ArmorSetMaterialRow(material: $0) })

        let activeCount = summary.skillBreakdowns.filter { $0.activatedSkill != nil }.count
        summaryLabel.stringValue = String(localized: "Skills: \(activeCount) · Def: \(summary.defenseTotal)–\(summary.maxDefenseTotal)", bundle: .module)
    }

    // MARK: - Actions

    @objc private func tabChanged(_ sender: Any?) {
        updateVisibleTable()
    }

    private func updateVisibleTable() {
        let idx = detailTabs.selectedSegment
        skillsTable.scrollView.isHidden = idx != 0
        statsTable.scrollView.isHidden = idx != 1
        materialsTable.scrollView.isHidden = idx != 2
    }

    private func handleSlotClicked(_ slot: MHEquipmentSlot) {
        if let part = slot.armorPart {
            onRequestPicker?(.armor(part))
        } else if slot == .talisman {
            onRequestPicker?(.talisman)
        }
    }

    private func handleClearSlot(_ slot: MHEquipmentSlot) {
        if let part = slot.armorPart {
            document.updateSet(actionName: String(localized: "Clear \(part.title)", bundle: .module)) { set in
                set.setArmorID(nil, for: part)
                set.setJewels([], for: slot)
            }
        } else if slot == .talisman {
            document.updateSet(actionName: String(localized: "Remove Talisman", bundle: .module)) { set in
                set.talisman = nil
                set.setJewels([], for: .talisman)
            }
        }
    }

    private func handleWeaponSlotsChanged(_ newSlots: Int) {
        document.updateSet(actionName: String(localized: "Change Weapon Slots", bundle: .module)) { set in
            set.weaponSlots = newSlots
            var remaining = newSlots
            var kept: [Int] = []
            for id in set.weaponJewels {
                let cost = summary.jewelsByID[id]?.slots ?? 1
                if cost <= remaining {
                    kept.append(id)
                    remaining -= cost
                }
            }
            set.weaponJewels = kept
        }
    }

    private func handleRemoveJewel(at index: Int, in slot: MHEquipmentSlot) {
        document.updateSet(actionName: String(localized: "Remove Decoration", bundle: .module)) { set in
            var jewels = set.jewels(for: slot)
            guard jewels.indices.contains(index) else { return }
            jewels.remove(at: index)
            set.setJewels(jewels, for: slot)
        }
    }
}

// MARK: - Table Row Wrappers

private struct SkillBreakdownRow {
    let breakdown: MHSkillCalculator.Breakdown
    var id: Int { breakdown.treeID }
}

private struct ArmorSetStatRow {
    let id: Int
    let partTitle: String
    let armorID: Int?
    let iconName: String?
    let armorName: String
    let defense: Int
    let maxDefense: Int
    let resistances: [Int]
    let isTotal: Bool
}

private struct ArmorSetMaterialRow {
    let material: MHArmorSetSummary.MaterialRow
    var id: Int { material.itemID }
}

// MARK: - Equipment Slot Row View

private final class EquipmentSlotRowView: NSView {
    let slot: MHEquipmentSlot

    var onSelectSlot: (() -> Void)?
    var onClearSlot: (() -> Void)?
    var onWeaponSlotsChanged: ((Int) -> Void)?
    var onAddJewel: (() -> Void)?
    var onReplaceJewel: ((Int) -> Void)?
    var onRemoveJewel: ((Int) -> Void)?

    private let iconView = PixelImageView()
    private let selectButton = NSButton(title: "", target: nil, action: nil)
    private let weaponSlotControl = NSSegmentedControl(labels: ["0", "1", "2", "3"], trackingMode: .selectOne, target: nil, action: nil)
    private let clearButton = NSButton()
    private let jewelsStack = NSStackView()

    init(slot: MHEquipmentSlot) {
        self.slot = slot
        super.init(frame: .zero)
        configureUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configureUI() {
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor

        iconView.image = NSImage(named: slot.iconName)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        selectButton.bezelStyle = .accessoryBarAction
        selectButton.isBordered = false
        selectButton.alignment = .left
        selectButton.lineBreakMode = .byTruncatingTail
        selectButton.font = .systemFont(ofSize: 12, weight: .medium)
        selectButton.target = self
        selectButton.action = #selector(slotPressed(_:))
        selectButton.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        weaponSlotControl.controlSize = .small
        weaponSlotControl.selectedSegment = 0
        weaponSlotControl.target = self
        weaponSlotControl.action = #selector(weaponSlotChanged(_:))
        weaponSlotControl.isHidden = slot != .weapon

        clearButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: String(localized: "Clear", bundle: .module))
        clearButton.isBordered = false
        clearButton.controlSize = .small
        clearButton.contentTintColor = .tertiaryLabelColor
        clearButton.target = self
        clearButton.action = #selector(clearPressed(_:))
        clearButton.isHidden = true

        jewelsStack.orientation = .horizontal
        jewelsStack.alignment = .centerY
        jewelsStack.spacing = 4

        let leftGroup = NSStackView(views: [iconView, selectButton, weaponSlotControl, clearButton])
        leftGroup.orientation = .horizontal
        leftGroup.alignment = .centerY
        leftGroup.spacing = 6

        let root = NSStackView(views: [leftGroup, NSView(), jewelsStack])
        root.orientation = .horizontal
        root.alignment = .centerY
        root.spacing = 8
        root.translatesAutoresizingMaskIntoConstraints = false

        addSubview(root)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 32),
            iconView.widthAnchor.constraint(equalToConstant: 20),
            iconView.heightAnchor.constraint(equalToConstant: 20),
            leftGroup.widthAnchor.constraint(greaterThanOrEqualToConstant: 210),
            root.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            root.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            root.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    func update(set: MHArmorSet, summary: MHArmorSetSummary) {
        switch slot {
        case .weapon:
            iconView.image = NSImage(named: slot.iconName)
            selectButton.title = String(localized: "Weapon Slots", bundle: .module)
            selectButton.isEnabled = false
            weaponSlotControl.isHidden = false
            weaponSlotControl.selectedSegment = min(max(set.weaponSlots, 0), 3)
            clearButton.isHidden = true

        case .head, .chest, .arms, .waist, .legs:
            let part = slot.armorPart!
            if let armor = summary.armorByPart[part] {
                iconView.image = NSImage(named: armor.iconName)
                selectButton.title = armor.name
                selectButton.contentTintColor = .labelColor
                clearButton.isHidden = false
            } else {
                iconView.image = NSImage(named: slot.iconName)
                selectButton.title = "\(part.title): \(String(localized: "None", bundle: .module))"
                selectButton.contentTintColor = .secondaryLabelColor
                clearButton.isHidden = true
            }

        case .talisman:
            if let talisman = set.talisman {
                iconView.image = NSImage(named: talisman.iconName)
                let summaryText = talismanLabel(talisman, summary: summary)
                selectButton.title = summaryText
                selectButton.contentTintColor = .labelColor
                clearButton.isHidden = false
            } else {
                iconView.image = NSImage(named: slot.iconName)
                selectButton.title = "\(slot.title): \(String(localized: "None", bundle: .module))"
                selectButton.contentTintColor = .secondaryLabelColor
                clearButton.isHidden = true
            }
        }

        rebuildJewels(set: set, summary: summary)
    }

    private func talismanLabel(_ talisman: MHTalisman, summary: MHArmorSetSummary) -> String {
        let treesByID = Dictionary(uniqueKeysWithValues: summary.skillBreakdowns.map { ($0.treeID, $0.treeName) })
        var parts: [String] = []
        if talisman.skillTree1ID > 0 {
            let name = treesByID[talisman.skillTree1ID] ?? "#\(talisman.skillTree1ID)"
            parts.append("\(name) \(NumberText.signedOrDash(talisman.skillTree1Points))")
        }
        if let tree2ID = talisman.skillTree2ID, tree2ID > 0 {
            let name = treesByID[tree2ID] ?? "#\(tree2ID)"
            parts.append("\(name) \(NumberText.signedOrDash(talisman.skillTree2Points))")
        }
        if parts.isEmpty {
            return String(localized: "Talisman (\(talisman.slots) Slots)", bundle: .module)
        }
        return parts.joined(separator: ", ")
    }

    private func rebuildJewels(set: MHArmorSet, summary: MHArmorSetSummary) {
        jewelsStack.arrangedSubviews.forEach {
            jewelsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let jewelIDs = set.jewels(for: slot)
        for (index, jewelID) in jewelIDs.enumerated() {
            let jewel = summary.jewelsByID[jewelID]
            let title = jewel?.displayName ?? "#\(jewelID)"

            let pill = NSStackView()
            pill.orientation = .horizontal
            pill.alignment = .centerY
            pill.spacing = 2

            let btn = NSButton(title: title, target: self, action: #selector(replaceJewelPressed(_:)))
            btn.tag = index
            btn.bezelStyle = .rounded
            btn.controlSize = .small
            if let iconName = jewel?.iconName, let img = NSImage(named: iconName) {
                img.size = NSSize(width: 14, height: 14)
                btn.image = img
                btn.imagePosition = .imageLeading
            }

            let del = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: String(localized: "Remove", bundle: .module))!, target: self, action: #selector(removeJewelPressed(_:)))
            del.tag = index
            del.isBordered = false
            del.controlSize = .mini
            del.contentTintColor = .secondaryLabelColor

            pill.addArrangedSubview(btn)
            pill.addArrangedSubview(del)
            jewelsStack.addArrangedSubview(pill)
        }

        let remaining = summary.remainingSlots(for: slot, in: set)
        if remaining > 0 {
            let addBtn = NSButton(title: "+\(remaining)", target: self, action: #selector(addJewelPressed(_:)))
            addBtn.bezelStyle = .rounded
            addBtn.controlSize = .small
            addBtn.toolTip = String(localized: "Add Decoration (\(remaining) slots free)", bundle: .module)
            jewelsStack.addArrangedSubview(addBtn)
        }
    }

    @objc private func slotPressed(_ sender: Any?) {
        onSelectSlot?()
    }

    @objc private func clearPressed(_ sender: Any?) {
        onClearSlot?()
    }

    @objc private func weaponSlotChanged(_ sender: NSSegmentedControl) {
        onWeaponSlotsChanged?(sender.selectedSegment)
    }

    @objc private func addJewelPressed(_ sender: Any?) {
        onAddJewel?()
    }

    @objc private func replaceJewelPressed(_ sender: NSButton) {
        onReplaceJewel?(sender.tag)
    }

    @objc private func removeJewelPressed(_ sender: NSButton) {
        onRemoveJewel?(sender.tag)
    }
}

nonisolated private struct SetObservation: Equatable, Sendable {
    let set: MHArmorSet
    let language: GameLanguage
}
