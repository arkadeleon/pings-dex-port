//
//  WeaponDetailViewController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import MHDexKit

/// The selected weapon: header, stats, equipment picture, sharpness (+0/+1), and detail tables.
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
    private let handicraftControl = NSSegmentedControl(labels: ["+0", "+1"], trackingMode: .selectOne, target: nil, action: nil)
    private let handicraftRow = NSStackView()

    private var sections: [(section: WeaponDetailSection, view: DetailSectionView, table: DetailTable)] = []
    private let selectionGroup = DetailSelectionGroup()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: WeaponDetailRequest?
    private var shownDetail: WeaponDetail?
    private var cachedTree: WeaponTree?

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
            let table = DetailTable(
                title: section.title,
                autosaveName: section.autosaveName,
                columns: section.columns,
                navigator: navigator,
                selectionGroup: selectionGroup
            )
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
        MH3GSettings.shared.weaponHandicraftLevel = sender.selectedSegment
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
        let handicraftLevel = MH3GSettings.shared.weaponHandicraftLevel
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
        let existingTree = cachedTree
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let tree: WeaponTree
                if let existingTree {
                    tree = existingTree
                } else {
                    tree = try await WeaponQueries.tree(in: database)
                }
                var content: WeaponDetailContent?
                if let detail = try await WeaponDetailQueries.find(weaponID, in: database, language: request.language) {
                    var rows: [WeaponDetailSection : [DetailRow]] = [:]
                    for section in sections where section.applies(to: detail.weapon.type) {
                        rows[section] = try await section.rows(weaponID: weaponID, tree: tree, in: database, language: request.language)
                    }
                    content = WeaponDetailContent(detail: detail, rows: rows)
                }
                guard let self, !Task.isCancelled else { return }
                cachedTree = tree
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
        picturesView.setPictures([EquipmentPicturesView.Picture(imageName: detail.pictureName, caption: nil)])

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
        var rows: [(String, String)] = [(String(localized: "Attack", table: "Dex"), NumberText.dashForZero(weapon.attack))]
        if weapon.type != .lightBowgun, weapon.type != .heavyBowgun {
            rows.append((
                String(localized: "SpAtk", table: "Dex"),
                weapon.specialAttacks.isEmpty ? String(localized: "NoSpAtk", table: "Dex") : weapon.specialAttackText
            ))
        }
        rows += [
            (String(localized: "Affinity", table: "Dex"), NumberText.percentOrDash(weapon.affinity)),
            (String(localized: "Defense", table: "Dex"), NumberText.signedOrDash(weapon.defense)),
            (String(localized: "Slot", table: "Dex"), NumberText.dashForZero(weapon.slots)),
        ]
        var specifics: [(String, String?)] = []
        switch weapon.type {
        case .gunlance:
            specifics = [(String(localized: "ShotType", table: "Dex"), detail.shellType)]
        case .switchAxe:
            specifics = [(String(localized: "Phial", table: "Dex"), detail.phial)]
        case .lightBowgun, .heavyBowgun:
            specifics = [
                (String(localized: "ReloadSpd", table: "Dex"), detail.reloadSpeed),
                (String(localized: "Recoil", table: "Dex"), detail.recoil),
                (String(localized: "Steadiness", table: "Dex"), detail.deviation),
            ]
        case .bow:
            specifics = [(String(localized: "ArcShot", table: "Dex"), detail.arcShot)]
            for (index, shot) in detail.chargeShots.enumerated() {
                specifics.append((String(localized: "ShotType", table: "Dex") + " \(index + 1)", shot))
            }
        default:
            break
        }
        rows += specifics.map { ($0.0, $0.1 ?? "–") }
        rows += [
            (String(localized: "ProducePx", table: "Dex"), NumberText.dashForZero(weapon.producePrice)),
            (String(localized: "UpgradePx", table: "Dex"), NumberText.dashForZero(weapon.upgradePrice)),
        ]

        var views: [(label: String, value: NSView)] = rows.map { label, value in
            let field = NSTextField(labelWithString: value)
            field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            field.isSelectable = true
            return (label, field)
        }
        if weapon.type == .huntingHorn {
            let index = rows.firstIndex { $0.0 == String(localized: "Slot", table: "Dex") }.map { $0 + 1 } ?? views.count
            views.insert((String(localized: "Notes"), noteIcons(detail.notes)), at: index)
        }
        return views
    }

    private func noteIcons(_ notes: [Int]) -> NSView {
        let icons = notes.map { note in
            let icon = PixelImageView()
            icon.image = NSImage(named: HornNote.iconName(note))
            icon.setAccessibilityLabel(HornNote.name(note))
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 16),
                icon.heightAnchor.constraint(equalToConstant: 16),
            ])
            return icon
        }
        let stack = NSStackView(views: icons)
        stack.spacing = 2
        return stack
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
