//
//  RiseTalismanEditorViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// Sheet for adding or editing a Rise / Sunbreak talisman: rarity, three tiered slots (`0…4`),
/// and up to two level-based skills.
final class RiseTalismanEditorViewController: NSViewController, NSTextFieldDelegate {
    private let skillTrees: [RiseTalismanSkillTreeOption]
    private let maxLevelByTreeID: [Int : Int]
    private let isEditingExisting: Bool
    private let onSave: (RiseTalisman) -> Void

    private var draft: RiseTalisman

    private let rarityPopUp = NSPopUpButton()
    private let slotPopUps = [NSPopUpButton(), NSPopUpButton(), NSPopUpButton()]
    private let slotPreview = SlotLevelsView()
    private let skill1PopUp = NSPopUpButton()
    private let skill1LevelField = NSTextField()
    private let skill1Stepper = NSStepper()
    private let skill2PopUp = NSPopUpButton()
    private let skill2LevelField = NSTextField()
    private let skill2Stepper = NSStepper()
    private let validationLabel = NSTextField(labelWithString: "")
    private let saveButton = NSButton(title: "", target: nil, action: nil)

    init(
        talisman: RiseTalisman? = nil,
        skillTrees: [RiseTalismanSkillTreeOption],
        sortByName: Bool,
        onSave: @escaping (RiseTalisman) -> Void
    ) {
        self.skillTrees = sortByName
            ? skillTrees.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            : skillTrees
        self.maxLevelByTreeID = Dictionary(uniqueKeysWithValues: skillTrees.map { ($0.id, $0.maxLevel) })
        self.isEditingExisting = talisman != nil
        self.onSave = onSave
        let defaultSkillID = self.skillTrees.first?.id ?? 1
        self.draft = talisman ?? RiseTalisman(rarity: RiseSetToolsConfiguration.current.maxTalismanRarity, slot1: 2, slot2: 0, slot3: 0, skillTree1ID: defaultSkillID, skillTree1Level: 1)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        configureControls()

        let titleLabel = NSTextField(labelWithString: isEditingExisting
            ? String(localized: "Edit Talisman", bundle: .module)
            : String(localized: "AddTalisman", table: "Dex"))
        titleLabel.font = .boldSystemFont(ofSize: NSFont.systemFontSize)

        let slotsRow = NSStackView(views: slotPopUps + [slotPreview])
        slotsRow.orientation = .horizontal
        slotsRow.alignment = .centerY
        slotsRow.spacing = 6

        let skill1Row = makeSkillRow(popUp: skill1PopUp, field: skill1LevelField, stepper: skill1Stepper)
        let skill2Row = makeSkillRow(popUp: skill2PopUp, field: skill2LevelField, stepper: skill2Stepper)

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "\(String(localized: "Rare", table: "Dex")):"), rarityPopUp],
            [NSTextField(labelWithString: "\(String(localized: "Slot", table: "Dex")):"), slotsRow],
            [NSTextField(labelWithString: "\(String(localized: "SkillTreeA", table: "Dex")):"), skill1Row],
            [NSTextField(labelWithString: "\(String(localized: "SkillTreeB", table: "Dex")):"), skill2Row],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 10

        validationLabel.font = .preferredFont(forTextStyle: .subheadline)
        validationLabel.textColor = .systemRed
        validationLabel.lineBreakMode = .byWordWrapping
        validationLabel.preferredMaxLayoutWidth = 360

        let cancelButton = NSButton(title: String(localized: "Cancel", bundle: .module), target: self, action: #selector(cancel(_:)))
        cancelButton.keyEquivalent = "\u{1b}"

        saveButton.title = isEditingExisting ? String(localized: "Save", bundle: .module) : String(localized: "Add", table: "Dex")
        saveButton.target = self
        saveButton.action = #selector(save(_:))
        saveButton.keyEquivalent = "\r"

        let buttons = NSStackView(views: [NSView(), cancelButton, saveButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let stack = NSStackView(views: [titleLabel, grid, validationLabel, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])

        self.view = container
        syncControls()
    }

    private func configureControls() {
        for rarity in 1...RiseSetToolsConfiguration.current.maxTalismanRarity {
            let item = NSMenuItem(title: String(rarity), action: nil, keyEquivalent: "")
            item.tag = rarity
            item.image = NSImage.pixelArt(named: String(format: "Amr_06%02d", rarity))
            rarityPopUp.menu?.addItem(item)
        }
        rarityPopUp.target = self
        rarityPopUp.action = #selector(rarityChanged(_:))

        for (index, popUp) in slotPopUps.enumerated() {
            popUp.tag = index
            for level in RiseTalisman.slotLevelRange {
                let title = level == 0 ? "–" : "Lv\(level)"
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                item.tag = level
                popUp.menu?.addItem(item)
            }
            popUp.target = self
            popUp.action = #selector(slotChanged(_:))
        }

        let none1 = NSMenuItem(title: String(localized: "None", bundle: .module), action: nil, keyEquivalent: "")
        none1.tag = 0
        skill1PopUp.menu?.addItem(none1)
        skill1PopUp.menu?.addItem(.separator())
        for tree in skillTrees {
            let item = NSMenuItem(title: tree.name, action: nil, keyEquivalent: "")
            item.tag = tree.id
            skill1PopUp.menu?.addItem(item)
        }
        skill1PopUp.target = self
        skill1PopUp.action = #selector(skill1Changed(_:))

        let none2 = NSMenuItem(title: String(localized: "None", bundle: .module), action: nil, keyEquivalent: "")
        none2.tag = -1
        skill2PopUp.menu?.addItem(none2)
        skill2PopUp.menu?.addItem(.separator())
        for tree in skillTrees {
            let item = NSMenuItem(title: tree.name, action: nil, keyEquivalent: "")
            item.tag = tree.id
            skill2PopUp.menu?.addItem(item)
        }
        skill2PopUp.target = self
        skill2PopUp.action = #selector(skill2Changed(_:))

        configureLevelField(skill1LevelField)
        configureLevelField(skill2LevelField)
        configureStepper(skill1Stepper, action: #selector(skill1StepperChanged(_:)))
        configureStepper(skill2Stepper, action: #selector(skill2StepperChanged(_:)))
    }

    private func configureLevelField(_ field: NSTextField) {
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.allowsFloats = false
        formatter.minimum = NSNumber(value: RiseTalisman.skillLevelRange.lowerBound)
        formatter.maximum = NSNumber(value: RiseTalisman.skillLevelRange.upperBound)
        field.formatter = formatter
        field.alignment = .right
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.delegate = self
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 46).isActive = true
    }

    private func configureStepper(_ stepper: NSStepper, action: Selector) {
        stepper.minValue = Double(RiseTalisman.skillLevelRange.lowerBound)
        stepper.maxValue = Double(RiseTalisman.skillLevelRange.upperBound)
        stepper.increment = 1
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = action
    }

    private func makeSkillRow(popUp: NSPopUpButton, field: NSTextField, stepper: NSStepper) -> NSStackView {
        popUp.translatesAutoresizingMaskIntoConstraints = false
        popUp.widthAnchor.constraint(equalToConstant: 200).isActive = true
        let row = NSStackView(views: [popUp, field, stepper])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        return row
    }

    private func maxLevel(for treeID: Int) -> Int {
        maxLevelByTreeID[treeID] ?? RiseTalisman.skillLevelRange.upperBound
    }

    private func syncControls() {
        rarityPopUp.selectItem(withTag: draft.rarity)

        let slotValues = [draft.slot1, draft.slot2, draft.slot3]
        for (popUp, value) in zip(slotPopUps, slotValues) {
            popUp.selectItem(withTag: value)
        }
        slotPreview.slotLevels = draft.slotLevels

        if !skill1PopUp.selectItem(withTag: draft.skillTree1ID) {
            skill1PopUp.selectItem(withTag: 0)
            draft.skillTree1ID = 0
            draft.skillTree1Level = 0
        }
        let hasSkill1 = draft.skillTree1ID > 0
        let max1 = hasSkill1 ? maxLevel(for: draft.skillTree1ID) : RiseTalisman.skillLevelRange.upperBound
        skill1Stepper.maxValue = Double(max1)
        if hasSkill1 {
            draft.skillTree1Level = min(max(draft.skillTree1Level, 1), max1)
        }
        skill1LevelField.isEnabled = hasSkill1
        skill1Stepper.isEnabled = hasSkill1
        skill1LevelField.integerValue = hasSkill1 ? draft.skillTree1Level : 0
        skill1Stepper.integerValue = hasSkill1 ? draft.skillTree1Level : 1

        let skill2Tag = draft.skillTree2ID ?? -1
        if !skill2PopUp.selectItem(withTag: skill2Tag) {
            skill2PopUp.selectItem(withTag: -1)
            draft.skillTree2ID = nil
            draft.skillTree2Level = 0
        }
        skill2PopUp.isEnabled = hasSkill1
        let hasSkill2 = hasSkill1 && draft.skillTree2ID != nil
        let max2 = draft.skillTree2ID.map { maxLevel(for: $0) } ?? RiseTalisman.skillLevelRange.upperBound
        skill2Stepper.maxValue = Double(max2)
        if hasSkill2 {
            draft.skillTree2Level = min(max(draft.skillTree2Level, 1), max2)
        }
        skill2LevelField.isEnabled = hasSkill2
        skill2Stepper.isEnabled = hasSkill2
        skill2LevelField.integerValue = hasSkill2 ? draft.skillTree2Level : 0
        skill2Stepper.integerValue = hasSkill2 ? draft.skillTree2Level : 1

        updateValidation()
    }

    private func updateValidation() {
        if let id2 = draft.skillTree2ID, draft.skillTree1ID > 0, id2 == draft.skillTree1ID {
            validationLabel.stringValue = String(localized: "Skill Tree A and Skill Tree B must be different.", bundle: .module)
        } else if draft.skillTree1ID == 0 && draft.slotLevels.isEmpty {
            validationLabel.stringValue = String(localized: "Choose at least one skill or decoration slot.", bundle: .module)
        } else {
            validationLabel.stringValue = ""
        }
        validationLabel.isHidden = validationLabel.stringValue.isEmpty
        saveButton.isEnabled = draft.isValidForEditing
    }

    // MARK: Actions

    @objc private func rarityChanged(_ sender: NSPopUpButton) {
        draft.rarity = sender.selectedTag()
        updateValidation()
    }

    @objc private func slotChanged(_ sender: NSPopUpButton) {
        let value = sender.selectedTag()
        switch sender.tag {
        case 0: draft.slot1 = value
        case 1: draft.slot2 = value
        case 2: draft.slot3 = value
        default: break
        }
        slotPreview.slotLevels = draft.slotLevels
        updateValidation()
    }

    @objc private func skill1Changed(_ sender: NSPopUpButton) {
        let tag = sender.selectedTag()
        if tag == 0 {
            draft.skillTree1ID = 0
            draft.skillTree1Level = 0
            draft.skillTree2ID = nil
            draft.skillTree2Level = 0
        } else {
            let wasEmpty = draft.skillTree1ID == 0
            draft.skillTree1ID = tag
            if wasEmpty || draft.skillTree1Level == 0 {
                draft.skillTree1Level = 1
            }
        }
        syncControls()
    }

    @objc private func skill2Changed(_ sender: NSPopUpButton) {
        let tag = sender.selectedTag()
        if tag == -1 {
            draft.skillTree2ID = nil
            draft.skillTree2Level = 0
        } else {
            let wasNil = draft.skillTree2ID == nil
            draft.skillTree2ID = tag
            if wasNil || draft.skillTree2Level == 0 {
                draft.skillTree2Level = 1
            }
        }
        syncControls()
    }

    @objc private func skill1StepperChanged(_ sender: NSStepper) {
        draft.skillTree1Level = sender.integerValue
        skill1LevelField.integerValue = draft.skillTree1Level
        updateValidation()
    }

    @objc private func skill2StepperChanged(_ sender: NSStepper) {
        draft.skillTree2Level = sender.integerValue
        skill2LevelField.integerValue = draft.skillTree2Level
        updateValidation()
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        if field === skill1LevelField {
            let max1 = maxLevel(for: draft.skillTree1ID)
            let clamped = min(max(field.integerValue, 1), max1)
            draft.skillTree1Level = clamped
            skill1Stepper.integerValue = clamped
        } else if field === skill2LevelField, let id2 = draft.skillTree2ID {
            let max2 = maxLevel(for: id2)
            let clamped = min(max(field.integerValue, 1), max2)
            draft.skillTree2Level = clamped
            skill2Stepper.integerValue = clamped
        }
        updateValidation()
    }

    @objc private func cancel(_ sender: Any?) {
        dismiss(nil)
    }

    @objc private func save(_ sender: Any?) {
        let normalized = RiseTalisman(
            id: draft.id,
            rarity: draft.rarity,
            slot1: draft.slot1,
            slot2: draft.slot2,
            slot3: draft.slot3,
            skillTree1ID: draft.skillTree1ID,
            skillTree1Level: draft.skillTree1Level,
            skillTree2ID: draft.skillTree2ID,
            skillTree2Level: draft.skillTree2Level
        )
        guard normalized.isValidForEditing else { return }
        onSave(normalized)
        dismiss(nil)
    }
}
