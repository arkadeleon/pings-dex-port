//
//  WeaponDetailViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The selected weapon: its icon, name, rarity and list stats. Phase 9 adds sharpness,
/// upgrades, materials and the class specifics.
final class WeaponDetailViewController: NSViewController {
    private let navigator: Navigator
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let rarityBadge = BadgeView()
    private let typeBadge = BadgeView()
    private let statsView = StatsGridView()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: WeaponDetailRequest?

    init(navigator: Navigator, settings: AppSettings = .shared) {
        self.navigator = navigator
        self.settings = settings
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
        stackView.addArrangedSubview(header)
        stackView.addArrangedSubview(statsView)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                WeaponDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                guard request.destination.module == .weapon else { return }
                self?.load(request)
            },
        ]
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    private func load(_ request: WeaponDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let weaponID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                let weapon = try await Weapon.find(weaponID, in: database, language: request.language)
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(weapon)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ weapon: Weapon?, error: (any Error)? = nil) {
        guard let weapon else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Weapon")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        iconView.image = NSImage(named: weapon.iconName)
        nameField.stringValue = weapon.name
        rarityBadge.text = BadgeView.rarity(weapon.rarity)
        typeBadge.text = weapon.type.title
        statsView.setRows([
            (String(localized: "Attack", table: "Dex"), NumberText.dashForZero(weapon.attack)),
            (String(localized: "SpAtk", table: "Dex"), weapon.specialAttacks.isEmpty ? String(localized: "NoSpAtk", table: "Dex") : weapon.specialAttackText),
            (String(localized: "Affinity", table: "Dex"), NumberText.percentOrDash(weapon.affinity)),
            (String(localized: "Defense", table: "Dex"), NumberText.signedOrDash(weapon.defense)),
            (String(localized: "Slot", table: "Dex"), NumberText.dashForZero(weapon.slots)),
            (String(localized: "ProducePx", table: "Dex"), NumberText.dashForZero(weapon.producePrice)),
            (String(localized: "UpgradePx", table: "Dex"), NumberText.dashForZero(weapon.upgradePrice)),
        ])
        stackView.isHidden = false
        emptyState.isHidden = true
        stackView.scrollToTop()
    }
}

/// What the weapon detail shows, compared to skip reloading when nothing changed.
private nonisolated struct WeaponDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}
