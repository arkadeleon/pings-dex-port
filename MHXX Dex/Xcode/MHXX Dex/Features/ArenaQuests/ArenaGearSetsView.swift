//
//  ArenaGearSetsView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit
import DexAppKit

/// An arena quest's five gear sets A–E, each a weapon, armor and item box table. They sit side
/// by side as the exe's `_Panel_A`…`E` do when the pane is wide enough, and otherwise one at a
/// time, picked with a segmented control.
final class ArenaGearSetsView: NSView {
    private let setControl = NSSegmentedControl()
    private let columns = NSStackView()
    private var setViews: [SetView] = []
    private var isSideBySide: Bool?
    private var selectedIndex = 0

    /// The narrowest a set's tables can be side by side.
    private static let minimumSetWidth: CGFloat = 160

    init(navigator: Navigator, selectionGroup: DetailSelectionGroup) {
        super.init(frame: .zero)
        setControl.segmentCount = ArenaGearSet.allCases.count
        for (index, set) in ArenaGearSet.allCases.enumerated() {
            setControl.setLabel(set.rawValue, forSegment: index)
        }
        setControl.trackingMode = .selectOne
        setControl.selectedSegment = 0
        setControl.target = self
        setControl.action = #selector(setChanged(_:))
        setControl.setAccessibilityLabel(String(localized: "Gear Set"))

        setViews = ArenaGearSet.allCases.map { SetView(set: $0, navigator: navigator, selectionGroup: selectionGroup) }
        for view in setViews {
            columns.addArrangedSubview(view)
        }
        columns.orientation = .horizontal
        columns.alignment = .top
        columns.distribution = .fillEqually
        columns.spacing = 12

        let stack = NSStackView(views: [setControl, columns])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            columns.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setGear(_ gear: [ArenaGearSet : ArenaGear], keepsSelection: Bool) {
        for view in setViews {
            view.setGear(gear[view.set] ?? ArenaGear(), keepsSelection: keepsSelection)
        }
    }

    @objc private func setChanged(_ sender: NSSegmentedControl) {
        selectedIndex = sender.selectedSegment
        isSideBySide = nil
        needsLayout = true
    }

    /// Switches between side by side and one at a time as the pane's width crosses what five
    /// sets need. The width comes from the pane, not the sets, so switching doesn't change it.
    override func layout() {
        let sideBySide = bounds.width >= Self.minimumSetWidth * CGFloat(setViews.count) + columns.spacing * CGFloat(setViews.count - 1)
        if sideBySide != isSideBySide {
            isSideBySide = sideBySide
            setControl.isHidden = sideBySide
            for (index, view) in setViews.enumerated() {
                view.isHidden = !sideBySide && index != selectedIndex
                view.showsTitle = sideBySide
            }
        }
        super.layout()
    }
}

/// One gear set: its title, then its weapon, armor and item box tables, each hidden when empty
/// (Palico quests have no item boxes).
private final class SetView: NSStackView {
    let set: ArenaGearSet
    private let titleField: NSTextField
    private let weaponTable: DetailTable
    private let armorTable: DetailTable
    private let itemTable: DetailTable

    var showsTitle: Bool {
        get { !titleField.isHidden }
        set { titleField.isHidden = !newValue }
    }

    init(set: ArenaGearSet, navigator: Navigator, selectionGroup: DetailSelectionGroup) {
        self.set = set
        titleField = NSTextField(labelWithString: set.rawValue)
        titleField.font = .preferredFont(forTextStyle: .subheadline)
        weaponTable = DetailTable(title: String(localized: "Weapon", table: "Dex"), autosaveName: "ArenaQuestDetail.weapons\(set.rawValue)", columns: ArenaGear.weaponColumns, navigator: navigator, selectionGroup: selectionGroup)
        armorTable = DetailTable(title: String(localized: "Armor", table: "Dex"), autosaveName: "ArenaQuestDetail.armor\(set.rawValue)", columns: ArenaGear.armorColumns, navigator: navigator, selectionGroup: selectionGroup)
        itemTable = DetailTable(title: String(localized: "Item Box"), autosaveName: "ArenaQuestDetail.items\(set.rawValue)", columns: ArenaGear.itemColumns, navigator: navigator, selectionGroup: selectionGroup)
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 8
        addArrangedSubview(titleField)
        for table in [weaponTable, armorTable, itemTable] {
            addArrangedSubview(table.view)
            table.view.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setGear(_ gear: ArenaGear, keepsSelection: Bool) {
        for (table, rows) in [(weaponTable, gear.weapons), (armorTable, gear.armor), (itemTable, gear.items)] {
            table.setRows(rows, keepsSelection: keepsSelection)
            table.view.isHidden = rows.isEmpty
        }
    }
}
