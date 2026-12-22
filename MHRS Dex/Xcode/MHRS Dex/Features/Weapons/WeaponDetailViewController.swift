//
//  WeaponDetailViewController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import MHDexKit

/// The selected weapon: header, stats grid with tiered + Rampage slots and class-specific fields,
/// equipment picture, sharpness gauge with Handicraft +0…+5, and detail tables.
final class WeaponDetailViewController: NSViewController {
    private let navigator: Navigator
    private let module: Module
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let rarityBadge = BadgeView()
    private let typeBadge = BadgeView()
    private let statsView = StatsGridView()
    private let picturesView = EquipmentPicturesView()

    private var sharpnessSection: DetailSectionView!
    private let sharpnessView = SharpnessView()
    private let handicraftControl = NSSegmentedControl(labels: ["+0", "+1", "+2", "+3", "+4", "+5"], trackingMode: .selectOne, target: nil, action: nil)
    private let handicraftRow = NSStackView()

    private var sections: [(section: WeaponDetailSection, view: DetailSectionView, table: DetailTable)] = []
    private let selectionGroup = DetailSelectionGroup()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: WeaponDetailRequest?
    private var shownDetail: WeaponDetail?

    init(context: DexWindowContext, module: Module = .weapon) {
        self.module = module
        self.navigator = context.navigator
        self.database = context.database
        self.settings = context.settings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let view = NSView()
        for subview in [stackView, emptyState] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
            NSLayoutConstraint.activate([
                subview.topAnchor.constraint(equalTo: view.topAnchor),
                subview.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                subview.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                subview.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
        }
        stackView.isHidden = true
        self.view = view

        stackView.addArrangedSubview(makeHeader())
        stackView.addArrangedSubview(statsView)
        stackView.addArrangedSubview(picturesView)
        stackView.addArrangedSubview(makeSharpnessSection())
        for section in WeaponDetailSection.allCases {
            let table = DetailTable(title: section.title, autosaveName: section.autosaveName, columns: section.columns, navigator: navigator, selectionGroup: selectionGroup)
            let sectionView = DetailSectionView(title: section.title, content: table.view)
            stackView.addArrangedSubview(sectionView)
            sections.append((section, sectionView, table))
        }
    }

    private func makeHeader() -> NSView {
        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let badges = NSStackView(views: [rarityBadge, typeBadge])
        badges.spacing = 6
        let titleStack = NSStackView(views: [nameField, badges])
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 4
        let header = NSStackView(views: [iconView, titleStack])
        header.alignment = .centerY
        header.spacing = 10
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 32),
            iconView.heightAnchor.constraint(equalToConstant: 32),
        ])
        return header
    }

    private func makeSharpnessSection() -> NSView {
        sharpnessView.maximumLength = WeaponDetail.sharpnessMaximumLength
        handicraftControl.target = self
        handicraftControl.action = #selector(handicraftChanged(_:))
        handicraftControl.setAccessibilityLabel(String(localized: "Handicraft"))
        let label = NSTextField(labelWithString: String(localized: "Handicraft") + ":")
        label.textColor = .secondaryLabelColor
        handicraftRow.setViews([label, handicraftControl], in: .leading)
        handicraftRow.spacing = 8

        let stack = NSStackView(views: [sharpnessView, handicraftRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        sharpnessSection = DetailSectionView(title: String(localized: "Sharpness", table: "Dex"), content: stack)
        return sharpnessSection
    }

    @objc private func handicraftChanged(_ sender: NSSegmentedControl) {
        MHRSSettings.shared.weaponHandicraftLevel = sender.selectedSegment
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                WeaponDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                guard let self, request.destination.module == module else { return }
                load(request)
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
        let hidesEmptySections = settings.hidesEmptySections
        let type = shownDetail?.weapon.type
        for (section, view, table) in sections {
            view.isHidden = type.map { !section.applies(to: $0) } ?? true || (hidesEmptySections && table.isEmpty)
        }
        let handicraftLevel = MHRSSettings.shared.weaponHandicraftLevel
        handicraftControl.selectedSegment = handicraftLevel
        sharpnessView.sharpness = shownDetail?.sharpness(handicraft: handicraftLevel)
    }

    // MARK: Loading

    private func load(_ request: WeaponDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let weaponID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let sections = sections.map(\.section)
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                var content: WeaponDetailContent?
                if let detail = try await WeaponDetailQuery.find(weaponID, in: database, language: request.language) {
                    var rows: [WeaponDetailSection : [DetailRow]] = [:]
                    for section in sections where section.applies(to: detail.weapon.type) {
                        rows[section] = try await section.rows(weaponID: weaponID, in: database, language: request.language)
                    }
                    content = WeaponDetailContent(detail: detail, rows: rows)
                }
                guard let self, !Task.isCancelled else { return }
                let isSameWeapon = shownRequest?.destination.entryID == weaponID
                shownRequest = request
                show(content, keepsScrollPosition: isSameWeapon)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ content: WeaponDetailContent?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        shownDetail = content?.detail
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Weapon")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        let detail = content.detail
        let weapon = detail.weapon
        iconView.image = NSImage(named: weapon.iconName)
        nameField.stringValue = weapon.name
        rarityBadge.text = BadgeView.rarity(weapon.rarity)
        typeBadge.text = weapon.type.title
        statsView.setRows(views: statsRows(detail))
        picturesView.setPictures([EquipmentPicturesView.Picture(imageName: weapon.pictureName, caption: nil)])

        sharpnessSection.isHidden = detail.sharpness == nil
        handicraftRow.isHidden = !detail.handicraftExtends

        for (section, _, table) in sections {
            table.setRows(content.rows[section] ?? [], keepsSelection: keepsScrollPosition)
        }
        view.needsLayout = true
        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    private func statsRows(_ detail: WeaponDetail) -> [(label: String, value: NSView)] {
        let weapon = detail.weapon
        func textField(_ text: String) -> NSTextField {
            let field = NSTextField(labelWithString: text)
            field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            field.isSelectable = true
            return field
        }

        var views: [(label: String, value: NSView)] = [
            (String(localized: "Attack", table: "Dex"), textField(NumberText.dashForZero(weapon.attack))),
        ]
        if !weapon.type.isBowgun {
            let spAtkText = weapon.specialAttacks.isEmpty ? String(localized: "NoSpAtk", table: "Dex") : weapon.specialAttackText
            views.append((String(localized: "SpAtk", table: "Dex"), textField(spAtkText)))
        }
        views += [
            (String(localized: "Affinity", table: "Dex"), textField(NumberText.percentOrDash(weapon.affinity))),
            (String(localized: "Defense", table: "Dex"), textField(NumberText.signedOrDash(weapon.defense))),
            (String(localized: "Slot", table: "Dex"), SlotLevelsView(slotLevels: weapon.slotLevels)),
        ]

        switch weapon.type {
        case .gunlance:
            views.append((String(localized: "ShotType", table: "Dex"), textField(detail.shellType ?? "–")))
        case .switchAxe, .chargeBlade:
            views.append((String(localized: "MHRPhialType", table: "Dex"), textField(detail.phialText ?? "–")))
        case .insectGlaive:
            views.append((String(localized: "MHRKinsectLevel", table: "Dex"), textField(NumberText.dashForZero(detail.kinsectLevel))))
        case .lightBowgun, .heavyBowgun:
            views += [
                (String(localized: "MHRReload", table: "Dex"), textField(detail.reloadSpeed ?? "–")),
                (String(localized: "MHRRecoil", table: "Dex"), textField(detail.recoil ?? "–")),
                (String(localized: "MHRDeviation", table: "Dex"), textField(detail.deviation ?? "–")),
            ]
        case .bow:
            views.append((String(localized: "MHRArcShot", table: "Dex"), textField(detail.arcShot ?? "–")))
            for (index, shot) in detail.chargeShots.enumerated() {
                let suffix = (index == 3 && detail.bowCharge4NeedsUnlock && shot != nil) ? " *" : ""
                views.append((String(localized: "MHRChargeShot", table: "Dex") + " \(index + 1)", textField((shot ?? "–") + suffix)))
            }
        default:
            break
        }

        views += [
            (String(localized: "ProducePx", table: "Dex"), textField(NumberText.dashForZero(weapon.producePrice))),
            (String(localized: "UpgradePx", table: "Dex"), textField(NumberText.dashForZero(weapon.upgradePrice))),
        ]
        return views
    }
}

private struct WeaponDetailContent: Sendable {
    let detail: WeaponDetail
    let rows: [WeaponDetailSection : [DetailRow]]
}

private struct WeaponDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}
