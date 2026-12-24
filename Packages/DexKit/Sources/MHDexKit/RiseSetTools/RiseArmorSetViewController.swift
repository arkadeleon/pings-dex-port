//
//  RiseArmorSetViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import Observation

/// Split view controller for an `.mhrsset` document window: equipment slots + live
/// skills/stats/materials on the left, and a collapsible picker panel on the right.
final class RiseArmorSetSplitViewController: NSSplitViewController {
    let document: RiseArmorSetDocument
    let mainViewController: RiseArmorSetMainViewController
    let pickerViewController: RiseArmorSetPickerViewController
    private var pickerItem: NSSplitViewItem!

    var isPickerCollapsed: Bool {
        pickerItem.isCollapsed
    }

    init(document: RiseArmorSetDocument, appContext: DexAppContext = .current) {
        self.document = document
        self.mainViewController = RiseArmorSetMainViewController(document: document, appContext: appContext)
        self.pickerViewController = RiseArmorSetPickerViewController(appContext: appContext)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let mainItem = NSSplitViewItem(viewController: mainViewController)
        mainItem.minimumThickness = 640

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
        pickerViewController.onSelectDecoration = { [weak self] slot, socketIndex, decoration in
            self?.applyDecoration(decoration, at: socketIndex, in: slot)
        }
        pickerViewController.onSelectRampageDecoration = { [weak self] decoration in
            self?.applyRampageDecoration(decoration)
        }
        pickerViewController.onSelectTalisman = { [weak self] talisman in
            self?.applyTalisman(talisman)
        }
        pickerViewController.onManageTalismans = {
            RiseTalismanWindowController.shared.showWindow(nil)
        }
    }

    func togglePicker() {
        pickerItem.animator().isCollapsed.toggle()
    }

    // MARK: - Document Mutations

    private func applyArmor(_ armor: RiseSetArmor?, for part: ArmorPart) {
        let actionName = armor != nil
            ? String(localized: "Equip \(armor!.name)", bundle: .module)
            : String(localized: "Clear \(part.title)", bundle: .module)
        let slot = RiseEquipmentSlot(rawValue: part.rawValue)!
        document.updateSet(actionName: actionName) { set in
            set.setArmorID(armor?.id, for: part)
            let newSlots = armor?.slotLevels ?? SlotLevels(0, 0, 0)
            set.setDecorations(self.pruneDecorations(set.decorations(for: slot), to: newSlots), for: slot)
        }
    }

    private func applyDecoration(_ decoration: RiseSetDecoration?, at socketIndex: Int, in slot: RiseEquipmentSlot) {
        let actionName = decoration != nil
            ? String(localized: "Socket \(decoration!.name)", bundle: .module)
            : String(localized: "Remove Decoration", bundle: .module)
        document.updateSet(actionName: actionName) { set in
            set.setDecoration(decoration?.id, at: socketIndex, in: slot)
        }
    }

    private func applyRampageDecoration(_ decoration: RiseSetRampageDecoration?) {
        let actionName = decoration != nil
            ? String(localized: "Socket \(decoration!.name)", bundle: .module)
            : String(localized: "Remove Rampage Decoration", bundle: .module)
        document.updateSet(actionName: actionName) { set in
            set.weaponRampageDecorationID = decoration?.id
        }
    }

    private func applyTalisman(_ talisman: RiseTalisman?) {
        let actionName = talisman != nil
            ? String(localized: "Set Talisman", bundle: .module)
            : String(localized: "Remove Talisman", bundle: .module)
        document.updateSet(actionName: actionName) { set in
            set.talisman = talisman
            let newSlots = talisman?.slotLevels ?? SlotLevels(0, 0, 0)
            set.setDecorations(self.pruneDecorations(set.talismanDecorations, to: newSlots), for: .talisman)
        }
    }

    private func pruneDecorations(_ ids: [Int?], to slotLevels: SlotLevels) -> [Int?] {
        let capacities = slotLevels.slots
        return (0..<3).map { index in
            guard index < ids.count, let id = ids[index] else { return nil }
            let slotLevel = capacities[index]
            let required = mainViewController.summary.decorationsByID[id]?.slot ?? 1
            return slotLevel >= required ? id : nil
        }
    }
}

// MARK: - Left Main Pane

final class RiseArmorSetMainViewController: NSViewController {
    private let document: RiseArmorSetDocument
    private let appContext: DexAppContext

    var onRequestPicker: ((RiseArmorSetPickerTarget) -> Void)?
    private(set) var summary: RiseArmorSetSummary = .empty

    private var slotRows: [RiseEquipmentSlot : EquipmentSlotRowView] = [:]
    private let detailTabs = NSSegmentedControl(
        labels: [
            String(localized: "Skill", table: "Dex"),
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

    init(document: RiseArmorSetDocument, appContext: DexAppContext = .current) {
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

        for slot in RiseEquipmentSlot.allCases {
            let row = EquipmentSlotRowView(slot: slot)
            row.onSelectSlot = { [weak self] in
                self?.handleSlotClicked(slot)
            }
            row.onClearSlot = { [weak self] in
                self?.handleClearSlot(slot)
            }
            row.onWeaponSlotLevelChanged = { [weak self] index, newLevel in
                self?.handleWeaponSlotChanged(index: index, level: newLevel)
            }
            row.onWeaponRampageSlotChanged = { [weak self] newLevel in
                self?.handleWeaponRampageSlotChanged(level: newLevel)
            }
            row.onSelectDecorationSocket = { [weak self] socketIndex, maxSlotLevel in
                self?.onRequestPicker?(.decoration(slot: slot, socketIndex: socketIndex, maxSlotLevel: maxSlotLevel))
            }
            row.onRemoveDecorationSocket = { [weak self] socketIndex in
                self?.handleRemoveDecoration(at: socketIndex, in: slot)
            }
            row.onSelectRampageSocket = { [weak self] maxSlotLevel in
                self?.onRequestPicker?(.rampageDecoration(maxSlotLevel: maxSlotLevel))
            }
            row.onRemoveRampageSocket = { [weak self] in
                self?.handleRemoveRampageDecoration()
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
        summaryLabel.lineBreakMode = .byTruncatingTail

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
            .text("Tree", title: String(localized: "Skill", table: "Dex"), width: 136, isHideable: false, icon: \.breakdown.iconName) {
                $0.breakdown.treeName
            },
        ]
        for (i, title) in slotTitles.enumerated() {
            var col = TableColumnSpec<SkillBreakdownRow>.formattedNumber(
                "Lv\(i)",
                title: title,
                width: 38,
                value: { Double($0.breakdown.slotLevels[i]) },
                text: { $0.breakdown.slotLevels[i] > 0 ? String($0.breakdown.slotLevels[i]) : "–" }
            )
            col.minWidth = 32
            skillCols.append(col)
        }
        var totalCol = TableColumnSpec<SkillBreakdownRow>.formattedNumber(
            "Total",
            title: String(localized: "Level", bundle: .module),
            width: 68,
            value: { Double($0.breakdown.activeLevel) },
            text: { $0.breakdown.levelText }
        )
        totalCol.style = { row in
            if row.breakdown.isOvercapped {
                return TableCellStyle(textColor: DexColor(210, 115, 20), isBold: true)
            }
            if row.breakdown.isMaxed {
                return TableCellStyle(textColor: DexColor(30, 145, 50), isBold: true)
            }
            return TableCellStyle(isBold: true)
        }
        skillCols.append(totalCol)

        skillCols.append(.text("Effect", title: String(localized: "Description", bundle: .module), width: 200) {
            $0.breakdown.activeDescription
        })

        skillsTable = ListTable(autosaveName: "ArmorSetSkillsTable", columns: skillCols, id: \.id)
        skillsTable.linkAction = { [appContext] row, colID in
            guard colID == "Tree" else { return nil }
            return {
                appContext.show(destination: DexDestination(moduleID: RiseSetToolsConfiguration.current.skillModuleID, entryID: row.id))
            }
        }
        skillsTable.tableView.onOpen = { [weak self] _ in
            guard let self, let row = self.skillsTable.selectedRow else { return }
            self.appContext.show(destination: DexDestination(moduleID: RiseSetToolsConfiguration.current.skillModuleID, entryID: row.id))
        }

        // Stats table
        var statCols: [TableColumnSpec<ArmorSetStatRow>] = [
            .text("Part", title: String(localized: "Part", bundle: .module), width: 54) { $0.partTitle },
            TableColumnSpec(
                id: "Armor",
                title: String(localized: "Armor", table: "Dex"),
                width: 164,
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
            .number("Def", title: String(localized: "Defense", table: "Dex"), width: 48) { $0.defense },
            .number("MaxDef", title: String(localized: "MaxDefense", table: "Dex"), width: 58) { $0.maxDefense },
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
                appContext.show(destination: DexDestination(moduleID: RiseSetToolsConfiguration.current.armorModuleID, entryID: armorID))
            }
        }
        statsTable.tableView.onOpen = { [weak self] _ in
            guard let self, let row = self.statsTable.selectedRow, let armorID = row.armorID else { return }
            self.appContext.show(destination: DexDestination(moduleID: RiseSetToolsConfiguration.current.armorModuleID, entryID: armorID))
        }

        // Materials table
        let materialCols: [TableColumnSpec<ArmorSetMaterialRow>] = [
            .text("Item", title: String(localized: "Item", table: "Dex"), width: 260, isHideable: false, icon: \.material.iconName) {
                $0.material.itemName
            },
            .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 70) { $0.material.quantity },
        ]
        materialsTable = ListTable(autosaveName: "ArmorSetMaterialsTable", columns: materialCols, id: \.id)
        materialsTable.linkAction = { [appContext] row, colID in
            guard colID == "Item" else { return nil }
            return {
                appContext.show(destination: DexDestination(moduleID: RiseSetToolsConfiguration.current.itemModuleID, entryID: row.id))
            }
        }
        materialsTable.tableView.onOpen = { [weak self] _ in
            guard let self, let row = self.materialsTable.selectedRow else { return }
            self.appContext.show(destination: DexDestination(moduleID: RiseSetToolsConfiguration.current.itemModuleID, entryID: row.id))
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
                let loaded = try await RiseArmorSetSummaryQuery.load(for: currentSet, in: database, language: language, hasRankColumn: RiseSetToolsConfiguration.current.supportsMasterRank, supportsRampageDecorations: RiseSetToolsConfiguration.current.supportsRampageDecorations)
                guard !Task.isCancelled else { return }
                self.summary = loaded
                self.applySummaryToUI(set: currentSet, summary: loaded)
            } catch {
                // Keep previous state on cancellation.
            }
        }
    }

    private func applySummaryToUI(set: RiseArmorSet, summary: RiseArmorSetSummary) {
        for slot in RiseEquipmentSlot.allCases {
            slotRows[slot]?.update(set: set, summary: summary)
        }

        skillsTable.setRows(summary.skillBreakdowns.map { SkillBreakdownRow(breakdown: $0) })

        var statRows: [ArmorSetStatRow] = ArmorPart.allCases.map { part in
            if let armor = summary.armorByPart[part] {
                ArmorSetStatRow(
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
                ArmorSetStatRow(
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

        var parts = [
            String(localized: "Skills: \(summary.skillBreakdowns.count)", bundle: .module),
            String(localized: "Def: \(summary.defenseTotal)–\(summary.maxDefenseTotal)", bundle: .module),
        ]
        if let rampage = summary.rampageDecoration {
            parts.append(rampage.rampageSkillName)
        }
        summaryLabel.stringValue = parts.joined(separator: " · ")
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

    private func handleSlotClicked(_ slot: RiseEquipmentSlot) {
        if let part = slot.armorPart {
            onRequestPicker?(.armor(part))
        } else if slot == .talisman {
            onRequestPicker?(.talisman)
        }
    }

    private func handleClearSlot(_ slot: RiseEquipmentSlot) {
        if let part = slot.armorPart {
            document.updateSet(actionName: String(localized: "Clear \(part.title)", bundle: .module)) { set in
                set.setArmorID(nil, for: part)
                set.setDecorations([nil, nil, nil], for: slot)
            }
        } else if slot == .talisman {
            document.updateSet(actionName: String(localized: "Remove Talisman", bundle: .module)) { set in
                set.talisman = nil
                set.setDecorations([nil, nil, nil], for: .talisman)
            }
        }
    }

    private func handleWeaponSlotChanged(index: Int, level: Int) {
        document.updateSet(actionName: String(localized: "Change Weapon Slots", bundle: .module)) { set in
            switch index {
            case 0: set.weaponSlot1 = level
            case 1: set.weaponSlot2 = level
            case 2: set.weaponSlot3 = level
            default: break
            }
            if let existingID = set.decorations(for: .weapon)[index] {
                let required = summary.decorationsByID[existingID]?.slot ?? 1
                if level < required {
                    set.setDecoration(nil, at: index, in: .weapon)
                }
            }
        }
    }

    private func handleWeaponRampageSlotChanged(level: Int) {
        document.updateSet(actionName: String(localized: "Change Rampage Slot", bundle: .module)) { set in
            set.weaponRampageSlot = level
            if let rampageID = set.weaponRampageDecorationID {
                let required = summary.rampageDecorationsByID[rampageID]?.slot ?? 1
                if level < required {
                    set.weaponRampageDecorationID = nil
                }
            }
        }
    }

    private func handleRemoveDecoration(at socketIndex: Int, in slot: RiseEquipmentSlot) {
        document.updateSet(actionName: String(localized: "Remove Decoration", bundle: .module)) { set in
            set.setDecoration(nil, at: socketIndex, in: slot)
        }
    }

    private func handleRemoveRampageDecoration() {
        document.updateSet(actionName: String(localized: "Remove Rampage Decoration", bundle: .module)) { set in
            set.weaponRampageDecorationID = nil
        }
    }
}

// MARK: - Table Row Wrappers

private struct SkillBreakdownRow {
    let breakdown: RiseSkillCalculator.Breakdown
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
    let material: RiseArmorSetSummary.MaterialRow
    var id: Int { material.itemID }
}

// MARK: - Equipment Slot Row View

private final class EquipmentSlotRowView: NSView {
    let slot: RiseEquipmentSlot

    var onSelectSlot: (() -> Void)?
    var onClearSlot: (() -> Void)?
    var onWeaponSlotLevelChanged: ((Int, Int) -> Void)?
    var onWeaponRampageSlotChanged: ((Int) -> Void)?
    var onSelectDecorationSocket: ((Int, Int) -> Void)?
    var onRemoveDecorationSocket: ((Int) -> Void)?
    var onSelectRampageSocket: ((Int) -> Void)?
    var onRemoveRampageSocket: (() -> Void)?

    private let iconView = PixelImageView()
    private let selectButton = NSButton(title: "", target: nil, action: nil)
    private let weaponSlotPopUps = [NSPopUpButton(), NSPopUpButton(), NSPopUpButton()]
    private let weaponRampagePopUp = NSPopUpButton()
    private let clearButton = NSButton()
    private let socketsStack = NSStackView()

    private var currentSlotLevels = SlotLevels(0, 0, 0)

    init(slot: RiseEquipmentSlot) {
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

        for (index, popUp) in weaponSlotPopUps.enumerated() {
            popUp.controlSize = .small
            popUp.tag = index
            for level in 0...4 {
                let item = NSMenuItem(title: level == 0 ? "–" : "Lv\(level)", action: nil, keyEquivalent: "")
                item.tag = level
                popUp.menu?.addItem(item)
            }
            popUp.target = self
            popUp.action = #selector(weaponSlotChanged(_:))
            popUp.isHidden = slot != .weapon
        }

        weaponRampagePopUp.controlSize = .small
        for level in 0...3 {
            let item = NSMenuItem(title: level == 0 ? "R–" : "R\(level)", action: nil, keyEquivalent: "")
            item.tag = level
            weaponRampagePopUp.menu?.addItem(item)
        }
        weaponRampagePopUp.target = self
        weaponRampagePopUp.action = #selector(weaponRampageChanged(_:))
        weaponRampagePopUp.isHidden = slot != .weapon || !RiseSetToolsConfiguration.current.supportsRampageDecorations

        clearButton.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: String(localized: "Clear", bundle: .module))
        clearButton.isBordered = false
        clearButton.controlSize = .small
        clearButton.contentTintColor = .tertiaryLabelColor
        clearButton.target = self
        clearButton.action = #selector(clearPressed(_:))
        clearButton.isHidden = true

        socketsStack.orientation = .horizontal
        socketsStack.alignment = .centerY
        socketsStack.spacing = 4

        var leftViews: [NSView] = [iconView, selectButton]
        if slot == .weapon {
            leftViews.append(contentsOf: weaponSlotPopUps)
            if RiseSetToolsConfiguration.current.supportsRampageDecorations {
                leftViews.append(weaponRampagePopUp)
            }
        } else {
            leftViews.append(clearButton)
        }
        let leftGroup = NSStackView(views: leftViews)
        leftGroup.orientation = .horizontal
        leftGroup.alignment = .centerY
        leftGroup.spacing = 4

        let root = NSStackView(views: [leftGroup, NSView(), socketsStack])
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

    func update(set: RiseArmorSet, summary: RiseArmorSetSummary) {
        currentSlotLevels = summary.slotLevels(for: slot, in: set)

        switch slot {
        case .weapon:
            iconView.image = NSImage(named: slot.iconName)
            selectButton.title = String(localized: "Weapon", table: "Dex")
            selectButton.isEnabled = false
            weaponSlotPopUps[0].selectItem(withTag: set.weaponSlot1)
            weaponSlotPopUps[1].selectItem(withTag: set.weaponSlot2)
            weaponSlotPopUps[2].selectItem(withTag: set.weaponSlot3)
            weaponRampagePopUp.selectItem(withTag: set.weaponRampageSlot)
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
                selectButton.title = talismanLabel(talisman, summary: summary)
                selectButton.contentTintColor = .labelColor
                clearButton.isHidden = false
            } else {
                iconView.image = NSImage(named: slot.iconName)
                selectButton.title = "\(slot.title): \(String(localized: "None", bundle: .module))"
                selectButton.contentTintColor = .secondaryLabelColor
                clearButton.isHidden = true
            }
        }

        rebuildSockets(set: set, summary: summary)
    }

    private func talismanLabel(_ talisman: RiseTalisman, summary: RiseArmorSetSummary) -> String {
        var parts: [String] = []
        if talisman.skillTree1ID > 0 {
            let name = summary.skillTreeNamesByID[talisman.skillTree1ID] ?? "#\(talisman.skillTree1ID)"
            parts.append("\(name) Lv\(talisman.skillTree1Level)")
        }
        if let tree2ID = talisman.skillTree2ID, tree2ID > 0 {
            let name = summary.skillTreeNamesByID[tree2ID] ?? "#\(tree2ID)"
            parts.append("\(name) Lv\(talisman.skillTree2Level)")
        }
        if parts.isEmpty {
            return "\(String(localized: "Talisman", table: "Dex")) (\(talisman.slotLevels.text))"
        }
        return parts.joined(separator: ", ")
    }

    private func rebuildSockets(set: RiseArmorSet, summary: RiseArmorSetSummary) {
        socketsStack.arrangedSubviews.forEach {
            socketsStack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let capacities = currentSlotLevels.slots
        let equipped = set.decorations(for: slot)

        for index in 0..<3 {
            let capacity = capacities[index]
            guard capacity > 0 else { continue }

            if let decorationID = equipped[index], let decoration = summary.decorationsByID[decorationID] {
                let pill = makeSocketPill(
                    title: decoration.name,
                    iconName: decoration.iconName,
                    tag: index,
                    selectAction: #selector(decorationSocketPressed(_:)),
                    removeAction: #selector(removeDecorationPressed(_:))
                )
                socketsStack.addArrangedSubview(pill)
            } else {
                let addBtn = NSButton(title: "+Lv\(capacity)", target: self, action: #selector(decorationSocketPressed(_:)))
                addBtn.tag = index
                addBtn.bezelStyle = .rounded
                addBtn.controlSize = .small
                addBtn.toolTip = String(localized: "Socket Decoration (Lv\(capacity) slot)", bundle: .module)
                socketsStack.addArrangedSubview(addBtn)
            }
        }

        if slot == .weapon && RiseSetToolsConfiguration.current.supportsRampageDecorations && set.weaponRampageSlot > 0 {
            if let rampageID = set.weaponRampageDecorationID, let rampage = summary.rampageDecorationsByID[rampageID] {
                let pill = makeSocketPill(
                    title: rampage.name,
                    iconName: rampage.iconName,
                    tag: 0,
                    selectAction: #selector(rampageSocketPressed(_:)),
                    removeAction: #selector(removeRampagePressed(_:))
                )
                socketsStack.addArrangedSubview(pill)
            } else {
                let addBtn = NSButton(title: "+R\(set.weaponRampageSlot)", target: self, action: #selector(rampageSocketPressed(_:)))
                addBtn.bezelStyle = .rounded
                addBtn.controlSize = .small
                addBtn.contentTintColor = .systemPurple
                addBtn.toolTip = String(localized: "Socket Rampage Decoration (Lv\(set.weaponRampageSlot) slot)", bundle: .module)
                socketsStack.addArrangedSubview(addBtn)
            }
        }
    }

    private func makeSocketPill(
        title: String,
        iconName: String,
        tag: Int,
        selectAction: Selector,
        removeAction: Selector
    ) -> NSStackView {
        let pill = NSStackView()
        pill.orientation = .horizontal
        pill.alignment = .centerY
        pill.spacing = 2

        let btn = NSButton(title: title, target: self, action: selectAction)
        btn.tag = tag
        btn.bezelStyle = .rounded
        btn.controlSize = .small
        if let img = NSImage(named: iconName)?.copy() as? NSImage {
            img.size = NSSize(width: 14, height: 14)
            btn.image = img
            btn.imagePosition = .imageLeading
        }

        let del = NSButton(
            image: NSImage(systemSymbolName: "xmark", accessibilityDescription: String(localized: "Remove", bundle: .module))!,
            target: self,
            action: removeAction
        )
        del.tag = tag
        del.isBordered = false
        del.controlSize = .mini
        del.contentTintColor = .secondaryLabelColor

        pill.addArrangedSubview(btn)
        pill.addArrangedSubview(del)
        return pill
    }

    @objc private func slotPressed(_ sender: Any?) {
        onSelectSlot?()
    }

    @objc private func clearPressed(_ sender: Any?) {
        onClearSlot?()
    }

    @objc private func weaponSlotChanged(_ sender: NSPopUpButton) {
        onWeaponSlotLevelChanged?(sender.tag, sender.selectedTag())
    }

    @objc private func weaponRampageChanged(_ sender: NSPopUpButton) {
        onWeaponRampageSlotChanged?(sender.selectedTag())
    }

    @objc private func decorationSocketPressed(_ sender: NSButton) {
        let index = sender.tag
        guard (0..<3).contains(index) else { return }
        let capacity = currentSlotLevels.slots[index]
        guard capacity > 0 else { return }
        onSelectDecorationSocket?(index, capacity)
    }

    @objc private func removeDecorationPressed(_ sender: NSButton) {
        onRemoveDecorationSocket?(sender.tag)
    }

    @objc private func rampageSocketPressed(_ sender: NSButton) {
        guard currentSlotLevels.rampage > 0 else { return }
        onSelectRampageSocket?(currentSlotLevels.rampage)
    }

    @objc private func removeRampagePressed(_ sender: NSButton) {
        onRemoveRampageSocket?()
    }
}

nonisolated private struct SetObservation: Equatable, Sendable {
    let set: RiseArmorSet
    let language: GameLanguage
}
