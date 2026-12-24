//
//  MHTalismanEditorViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// Sheet for adding or editing a talisman: rarity, slots, and up to two skill trees with
/// points in `-10...14`, matching `Form_Dex_Asf_Tls`.
final class MHTalismanEditorViewController: NSViewController, NSTextFieldDelegate {
    private let skillTrees: [MHTalismanSkillTreeOption]
    private let isEditingExisting: Bool
    private let onSave: (MHTalisman) -> Void

    private var draft: MHTalisman

    private let rarityPopUp = NSPopUpButton()
    private let slotControl = NSSegmentedControl(labels: ["0", "1", "2", "3"], trackingMode: .selectOne, target: nil, action: nil)
    private let skill1PopUp = NSPopUpButton()
    private let skill1PointsField = NSTextField()
    private let skill1Stepper = NSStepper()
    private let skill2PopUp = NSPopUpButton()
    private let skill2PointsField = NSTextField()
    private let skill2Stepper = NSStepper()
    private let validationLabel = NSTextField(labelWithString: "")
    private let saveButton = NSButton(title: "", target: nil, action: nil)

    init(
        talisman: MHTalisman? = nil,
        skillTrees: [MHTalismanSkillTreeOption],
        sortByName: Bool,
        onSave: @escaping (MHTalisman) -> Void
    ) {
        self.skillTrees = sortByName
            ? skillTrees.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            : skillTrees
        self.isEditingExisting = talisman != nil
        self.onSave = onSave
        let defaultSkillID = self.skillTrees.first?.id ?? 1
        self.draft = talisman ?? MHTalisman(skillTree1ID: defaultSkillID)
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
            : String(localized: "Add Talisman", bundle: .module))
        titleLabel.font = .boldSystemFont(ofSize: NSFont.systemFontSize)

        let skill1Row = makeSkillRow(popUp: skill1PopUp, field: skill1PointsField, stepper: skill1Stepper)
        let skill2Row = makeSkillRow(popUp: skill2PopUp, field: skill2PointsField, stepper: skill2Stepper)

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "\(String(localized: "Rare", bundle: .module)):"), rarityPopUp],
            [NSTextField(labelWithString: "\(String(localized: "Slot", bundle: .module)):"), slotControl],
            [NSTextField(labelWithString: "\(String(localized: "Skill Tree A", bundle: .module)):"), skill1Row],
            [NSTextField(labelWithString: "\(String(localized: "Skill Tree B", bundle: .module)):"), skill2Row],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.columnSpacing = 8
        grid.rowSpacing = 10

        validationLabel.font = .preferredFont(forTextStyle: .subheadline)
        validationLabel.textColor = .systemRed
        validationLabel.lineBreakMode = .byWordWrapping
        validationLabel.preferredMaxLayoutWidth = 340

        let cancelButton = NSButton(title: String(localized: "Cancel", bundle: .module), target: self, action: #selector(cancel(_:)))
        cancelButton.keyEquivalent = "\u{1b}"

        saveButton.title = isEditingExisting ? String(localized: "Save", bundle: .module) : String(localized: "Add", bundle: .module)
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
        for rarity in MHTalisman.rarityRange {
            let item = NSMenuItem(title: String(rarity), action: nil, keyEquivalent: "")
            item.tag = rarity
            item.image = NSImage.pixelArt(named: String(format: "Amr_06%02d", rarity))
            rarityPopUp.menu?.addItem(item)
        }
        rarityPopUp.target = self
        rarityPopUp.action = #selector(rarityChanged(_:))

        slotControl.target = self
        slotControl.action = #selector(slotChanged(_:))

        for tree in skillTrees {
            let item = NSMenuItem(title: tree.name, action: nil, keyEquivalent: "")
            item.tag = tree.id
            skill1PopUp.menu?.addItem(item)
        }
        skill1PopUp.target = self
        skill1PopUp.action = #selector(skill1Changed(_:))

        let noneItem = NSMenuItem(title: String(localized: "None", bundle: .module), action: nil, keyEquivalent: "")
        noneItem.tag = -1
        skill2PopUp.menu?.addItem(noneItem)
        skill2PopUp.menu?.addItem(.separator())
        for tree in skillTrees {
            let item = NSMenuItem(title: tree.name, action: nil, keyEquivalent: "")
            item.tag = tree.id
            skill2PopUp.menu?.addItem(item)
        }
        skill2PopUp.target = self
        skill2PopUp.action = #selector(skill2Changed(_:))

        configurePointsField(skill1PointsField)
        configurePointsField(skill2PointsField)

        configureStepper(skill1Stepper, action: #selector(skill1StepperChanged(_:)))
        configureStepper(skill2Stepper, action: #selector(skill2StepperChanged(_:)))
    }

    private func configurePointsField(_ field: NSTextField) {
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.allowsFloats = false
        formatter.minimum = NSNumber(value: MHTalisman.pointsRange.lowerBound)
        formatter.maximum = NSNumber(value: MHTalisman.pointsRange.upperBound)
        field.formatter = formatter
        field.alignment = .right
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.delegate = self
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 52).isActive = true
    }

    private func configureStepper(_ stepper: NSStepper, action: Selector) {
        stepper.minValue = Double(MHTalisman.pointsRange.lowerBound)
        stepper.maxValue = Double(MHTalisman.pointsRange.upperBound)
        stepper.increment = 1
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = action
    }

    private func makeSkillRow(popUp: NSPopUpButton, field: NSTextField, stepper: NSStepper) -> NSStackView {
        popUp.translatesAutoresizingMaskIntoConstraints = false
        popUp.widthAnchor.constraint(equalToConstant: 190).isActive = true
        let row = NSStackView(views: [popUp, field, stepper])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        return row
    }

    private func syncControls() {
        rarityPopUp.selectItem(withTag: draft.rarity)
        slotControl.selectedSegment = draft.slots
        if !skill1PopUp.selectItem(withTag: draft.skillTree1ID) {
            skill1PopUp.selectItem(at: 0)
            if let tag = skill1PopUp.selectedItem?.tag {
                draft.skillTree1ID = tag
            }
        }
        skill1PointsField.integerValue = draft.skillTree1Points
        skill1Stepper.integerValue = draft.skillTree1Points

        let skill2Tag = draft.skillTree2ID ?? -1
        if !skill2PopUp.selectItem(withTag: skill2Tag) {
            skill2PopUp.selectItem(withTag: -1)
            draft.skillTree2ID = nil
            draft.skillTree2Points = 0
        }
        let hasSkill2 = draft.skillTree2ID != nil
        skill2PointsField.isEnabled = hasSkill2
        skill2Stepper.isEnabled = hasSkill2
        skill2PointsField.integerValue = hasSkill2 ? draft.skillTree2Points : 0
        skill2Stepper.integerValue = hasSkill2 ? draft.skillTree2Points : 0

        updateValidation()
    }

    private func updateValidation() {
        if let id2 = draft.skillTree2ID, id2 == draft.skillTree1ID {
            validationLabel.stringValue = String(localized: "Skill Tree A and Skill Tree B must be different.", bundle: .module)
        } else if draft.skillTree1Points == 0 || (draft.skillTree2ID != nil && draft.skillTree2Points == 0) {
            validationLabel.stringValue = String(localized: "Skill points cannot be 0.", bundle: .module)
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

    @objc private func slotChanged(_ sender: NSSegmentedControl) {
        draft.slots = sender.selectedSegment
        updateValidation()
    }

    @objc private func skill1Changed(_ sender: NSPopUpButton) {
        draft.skillTree1ID = sender.selectedTag()
        updateValidation()
    }

    @objc private func skill2Changed(_ sender: NSPopUpButton) {
        let tag = sender.selectedTag()
        if tag == -1 {
            draft.skillTree2ID = nil
            draft.skillTree2Points = 0
        } else {
            let wasNil = draft.skillTree2ID == nil
            draft.skillTree2ID = tag
            if wasNil && draft.skillTree2Points == 0 {
                draft.skillTree2Points = 1
            }
        }
        syncControls()
    }

    @objc private func skill1StepperChanged(_ sender: NSStepper) {
        draft.skillTree1Points = sender.integerValue
        skill1PointsField.integerValue = draft.skillTree1Points
        updateValidation()
    }

    @objc private func skill2StepperChanged(_ sender: NSStepper) {
        draft.skillTree2Points = sender.integerValue
        skill2PointsField.integerValue = draft.skillTree2Points
        updateValidation()
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        let clamped = min(max(field.integerValue, MHTalisman.pointsRange.lowerBound), MHTalisman.pointsRange.upperBound)
        if field === skill1PointsField {
            draft.skillTree1Points = clamped
            skill1Stepper.integerValue = clamped
        } else if field === skill2PointsField {
            draft.skillTree2Points = clamped
            skill2Stepper.integerValue = clamped
        }
        updateValidation()
    }

    @objc private func cancel(_ sender: Any?) {
        dismiss(nil)
    }

    @objc private func save(_ sender: Any?) {
        guard draft.isValidForEditing else { return }
        onSave(draft)
        dismiss(nil)
    }
}
