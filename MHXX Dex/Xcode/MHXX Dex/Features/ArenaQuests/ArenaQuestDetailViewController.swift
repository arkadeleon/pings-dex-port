//
//  ArenaQuestDetailViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit
import DexAppKit

/// The selected arena quest, as form `h`: its board icon and name, location, players, reward
/// and clear times, its monsters, the five gear sets and the rewards.
final class ArenaQuestDetailViewController: NSViewController {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    private let stackView = DetailStackView()
    private let emptyState = EmptyStateView(title: String(localized: "No Selection"))
    private let iconView = PixelImageView()
    private let nameField = NSTextField(labelWithString: "")
    private let statsView = StatsGridView()
    private let selectionGroup = DetailSelectionGroup()
    private var monsterSection: DetailSectionView!
    private var monsterTable: DetailTable!
    private var gearSection: DetailSectionView!
    private var gearView: ArenaGearSetsView!
    private var rewardSection: DetailSectionView!
    private var rewardTable: DetailTable!
    private var locationLink: Destination?
    private var hasGear = false

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var shownRequest: ArenaQuestDetailRequest?

    init(context: DexWindowContext) {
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

        nameField.font = .preferredFont(forTextStyle: .title2)
        nameField.isSelectable = true
        nameField.lineBreakMode = .byTruncatingTail
        nameField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let header = NSStackView(views: [iconView, nameField])
        header.alignment = .centerY
        header.spacing = 10
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 32),
            iconView.heightAnchor.constraint(equalToConstant: 32),
        ])
        stackView.addArrangedSubview(header)
        stackView.addArrangedSubview(statsView)

        let monsterTitle = String(localized: "Monster", table: "Dex")
        monsterTable = DetailTable(title: monsterTitle, autosaveName: "ArenaQuestDetail.monsters", columns: ArenaQuestDetail.monsterColumns, navigator: navigator, selectionGroup: selectionGroup)
        monsterSection = DetailSectionView(title: monsterTitle, content: monsterTable.view)
        stackView.addArrangedSubview(monsterSection)

        gearView = ArenaGearSetsView(navigator: navigator, selectionGroup: selectionGroup)
        gearSection = DetailSectionView(title: String(localized: "Gear Set"), content: gearView)
        stackView.addArrangedSubview(gearSection)

        let rewardTitle = String(localized: "Reward", table: "Dex")
        rewardTable = DetailTable(title: rewardTitle, autosaveName: "ArenaQuestDetail.rewards", columns: ArenaQuestDetail.rewardColumns, navigator: navigator, selectionGroup: selectionGroup)
        rewardSection = DetailSectionView(title: rewardTitle, content: rewardTable.view)
        stackView.addArrangedSubview(rewardSection)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [navigator, settings] in
                ArenaQuestDetailRequest(destination: navigator.destination, language: settings.gameLanguage)
            }) { [weak self] request in
                // Leaving the module keeps the quest, so coming back doesn't reload it.
                guard request.destination.module == .arenaQuest else { return }
                self?.load(request)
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
        // Hide Empty Panels applies as soon as it's switched in Settings.
        let hidesEmptySections = settings.hidesEmptySections
        monsterSection.isHidden = hidesEmptySections && monsterTable.isEmpty
        gearSection.isHidden = hidesEmptySections && !hasGear
        rewardSection.isHidden = hidesEmptySections && rewardTable.isEmpty
    }

    // MARK: Loading

    private func load(_ request: ArenaQuestDetailRequest) {
        guard request != shownRequest else { return }
        loadTask?.cancel()
        guard let questID = request.destination.entryID else {
            shownRequest = request
            show(nil)
            return
        }
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                var content: ArenaQuestDetailContent?
                if let quest = try await ArenaQuest.find(questID, in: database, language: request.language) {
                    content = ArenaQuestDetailContent(
                        quest: quest,
                        monsters: try await ArenaQuestDetail.monsterRows(quest, in: database, language: request.language),
                        gear: try await ArenaGear.all(for: quest, in: database, language: request.language),
                        rewards: try await ArenaQuestDetail.rewardRows(questID, in: database, language: request.language)
                    )
                }
                guard let self, !Task.isCancelled else { return }
                let isSameQuest = shownRequest?.destination.entryID == questID
                shownRequest = request
                show(content, keepsScrollPosition: isSameQuest)
            } catch {
                guard let self, !Task.isCancelled else { return }
                shownRequest = request
                show(nil, error: error)
            }
        }
    }

    private func show(_ content: ArenaQuestDetailContent?, keepsScrollPosition: Bool = false, error: (any Error)? = nil) {
        guard let content else {
            stackView.isHidden = true
            emptyState.isHidden = false
            emptyState.title = error == nil ? String(localized: "No Selection") : String(localized: "Can’t Load Arena Quest")
            emptyState.message = error?.localizedDescription ?? ""
            return
        }
        let quest = content.quest
        iconView.image = NSImage(named: quest.boardIconName)
        nameField.stringValue = quest.name

        // The exe shows the clear times under the headers S, A and B.
        locationLink = Location.listedID(for: quest.locationID).map { Destination(module: .location, entryID: $0) }
        let location: NSView = locationLink == nil ? StatsGridView.valueField(quest.location) : locationButton(quest.location)
        statsView.setRows(views: [
            (String(localized: "Location", table: "Dex"), location),
            (String(localized: "Players"), StatsGridView.valueField(String(quest.players))),
            (String(localized: "Reward", table: "Dex"), StatsGridView.valueField(NumberText.dashForZero(quest.reward))),
            (String(localized: "Time", table: "Dex"), StatsGridView.valueField("S \(quest.timeS)   A \(quest.timeA)   B \(quest.timeB)")),
        ])

        monsterTable.setRows(content.monsters, keepsSelection: keepsScrollPosition)
        gearView.setGear(content.gear, keepsSelection: keepsScrollPosition)
        hasGear = content.gear.values.contains { !$0.isEmpty }
        rewardTable.setRows(content.rewards, keepsSelection: keepsScrollPosition)
        view.needsLayout = true

        stackView.isHidden = false
        emptyState.isHidden = true
        if !keepsScrollPosition {
            stackView.scrollToTop()
        }
    }

    /// The location, styled as a link to the Locations module.
    private func locationButton(_ title: String) -> NSButton {
        let button = NSButton(title: title, target: self, action: #selector(followLocationLink(_:)))
        button.isBordered = false
        button.contentTintColor = .linkColor
        return button
    }

    @objc private func followLocationLink(_ sender: NSButton) {
        guard let locationLink else { return }
        navigator.go(to: locationLink)
    }
}

/// A loaded arena quest.
private nonisolated struct ArenaQuestDetailContent: Sendable {
    let quest: ArenaQuest
    let monsters: [DetailRow]
    let gear: [ArenaGearSet: ArenaGear]
    let rewards: [DetailRow]
}

/// What the arena quest detail shows, compared to skip reloading when nothing changed.
private nonisolated struct ArenaQuestDetailRequest: Equatable, Sendable {
    let destination: Destination
    let language: GameLanguage
}
