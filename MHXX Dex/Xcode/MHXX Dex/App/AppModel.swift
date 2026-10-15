//
//  AppModel.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation
import Observation

/// App-wide state: navigation, settings and the shared database.
@Observable
final class AppModel {
    var selectedModule: Module? = .monster

    /// The monster shown in the detail column of the Monsters module.
    var selectedMonsterID: Monster.ID?

    /// The location shown in the detail column of the Locations module.
    var selectedLocationID: Location.ID?

    /// The item shown in the detail column of the Items module.
    var selectedItemID: Item.ID?

    /// The weapon class shown in the Weapons module.
    var selectedWeaponType: WeaponType = .greatSword

    /// The weapon shown in the detail column of the Weapons module.
    var selectedWeaponID: Weapon.ID?

    /// The armor piece shown in the detail column of the Armor module.
    var selectedArmorID: Armor.ID?

    /// The skill tree shown in the detail column of the Skills module.
    var selectedSkillTreeID: SkillTree.ID?

    /// The decoration shown in the detail column of the Decorations module.
    var selectedJewelID: Jewel.ID?

    /// The quest shown in the detail column of the Quests module.
    var selectedQuestID: Quest.ID?

    /// The arena quest shown in the detail column of the Arena Quests module.
    var selectedArenaQuestID: ArenaQuest.ID?

    /// The weapon shown in the detail column of the Palico Weapons module.
    var selectedPalicoWeaponID: PalicoWeapon.ID?

    /// The armor piece shown in the detail column of the Palico Armor module.
    var selectedPalicoArmorID: PalicoArmor.ID?

    // Each list's search and filters. They live here rather than in the list views, which are
    // rebuilt whenever another module is selected (including by a cross-link).
    let monsterList = MonsterListState()
    let locationList = LocationListState()
    let itemList = ItemListState()
    let weaponList = WeaponListState()
    let armorList = ArmorListState()
    let skillTreeList = SkillTreeListState()
    let jewelList = JewelListState()
    let questList = QuestListState()
    let arenaQuestList = ArenaQuestListState()
    let palicoWeaponList = PalicoWeaponListState()
    let palicoArmorList = PalicoArmorListState()

    /// The language of game data. The interface language follows the system instead.
    var gameLanguage: GameLanguage {
        didSet { defaults.set(gameLanguage.rawValue, forKey: Keys.gameLanguage) }
    }

    /// Hide detail sections that have no rows (the Windows app's "Hide Empty Panels").
    var hideEmptySections: Bool {
        didSet { defaults.set(hideEmptySections, forKey: Keys.hideEmptySections) }
    }

    /// Sort filter and picker options by name (the Windows app's "Sort Filter Lists Alphabetically").
    var sortFilterListsAlphabetically: Bool {
        didSet { defaults.set(sortFilterListsAlphabetically, forKey: Keys.sortFilterListsAlphabetically) }
    }

    /// The game database, or `nil` when it failed to open (see `databaseError`).
    let database: Database?
    let databaseError: DatabaseError?

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if defaults.object(forKey: Keys.gameLanguage) != nil,
           let language = GameLanguage(rawValue: defaults.integer(forKey: Keys.gameLanguage)) {
            gameLanguage = language
        } else {
            gameLanguage = .preferred()
        }
        hideEmptySections = defaults.object(forKey: Keys.hideEmptySections) as? Bool ?? true
        sortFilterListsAlphabetically = defaults.bool(forKey: Keys.sortFilterListsAlphabetically)

        do {
            database = try Database()
            databaseError = nil
        } catch {
            database = nil
            databaseError = error
        }
    }

    /// Switches to the Monsters module and shows a monster.
    func show(monster id: Monster.ID) {
        selectedModule = .monster
        selectedMonsterID = id
    }

    /// Switches to the Locations module and shows a location.
    func show(location id: Location.ID) {
        selectedModule = .location
        selectedLocationID = id
    }

    /// Switches to the Weapons module, picks the weapon's class and shows the weapon.
    func show(weapon id: Weapon.ID, type: WeaponType) {
        selectedModule = .weapon
        selectedWeaponType = type
        selectedWeaponID = id
    }

    /// Switches to the Armor module and shows a piece.
    func show(armor id: Armor.ID) {
        selectedModule = .armor
        selectedArmorID = id
    }

    /// Switches to the Skills module and shows a skill tree.
    func show(skillTree id: SkillTree.ID) {
        selectedModule = .skill
        selectedSkillTreeID = id
    }

    /// Switches to the Decorations module and shows a decoration recipe.
    func show(jewel id: Jewel.ID) {
        selectedModule = .decoration
        selectedJewelID = id
    }

    /// Switches to the Quests module and shows a quest.
    func show(quest id: Quest.ID) {
        selectedModule = .quest
        selectedQuestID = id
    }

    /// Switches to the Arena Quests module and shows an arena quest.
    func show(arenaQuest id: ArenaQuest.ID) {
        selectedModule = .arenaQuest
        selectedArenaQuestID = id
    }

    /// Switches to the Palico Weapons module and shows a weapon.
    func show(palicoWeapon id: PalicoWeapon.ID) {
        selectedModule = .palicoWeapon
        selectedPalicoWeaponID = id
    }

    /// Switches to the Palico Armor module and shows a piece.
    func show(palicoArmor id: PalicoArmor.ID) {
        selectedModule = .palicoArmor
        selectedPalicoArmorID = id
    }

    /// Switches to the Items module and shows an item.
    func show(item id: Item.ID) {
        selectedModule = .item
        selectedItemID = id
    }

    // MARK: History

    /// Everything a back or forward step restores: the module and every module's selection.
    struct HistoryEntry: Equatable {
        var module: Module?
        var monsterID: Monster.ID?
        var locationID: Location.ID?
        var itemID: Item.ID?
        var weaponType: WeaponType
        var weaponID: Weapon.ID?
        var armorID: Armor.ID?
        var skillTreeID: SkillTree.ID?
        var jewelID: Jewel.ID?
        var questID: Quest.ID?
        var arenaQuestID: ArenaQuest.ID?
        var palicoWeaponID: PalicoWeapon.ID?
        var palicoArmorID: PalicoArmor.ID?
    }

    var historyEntry: HistoryEntry {
        get {
            HistoryEntry(
                module: selectedModule,
                monsterID: selectedMonsterID,
                locationID: selectedLocationID,
                itemID: selectedItemID,
                weaponType: selectedWeaponType,
                weaponID: selectedWeaponID,
                armorID: selectedArmorID,
                skillTreeID: selectedSkillTreeID,
                jewelID: selectedJewelID,
                questID: selectedQuestID,
                arenaQuestID: selectedArenaQuestID,
                palicoWeaponID: selectedPalicoWeaponID,
                palicoArmorID: selectedPalicoArmorID
            )
        }
        set {
            selectedModule = newValue.module
            selectedMonsterID = newValue.monsterID
            selectedLocationID = newValue.locationID
            selectedItemID = newValue.itemID
            selectedWeaponType = newValue.weaponType
            selectedWeaponID = newValue.weaponID
            selectedArmorID = newValue.armorID
            selectedSkillTreeID = newValue.skillTreeID
            selectedJewelID = newValue.jewelID
            selectedQuestID = newValue.questID
            selectedArenaQuestID = newValue.arenaQuestID
            selectedPalicoWeaponID = newValue.palicoWeaponID
            selectedPalicoArmorID = newValue.palicoArmorID
        }
    }

    private(set) var backHistory: [HistoryEntry] = []
    private(set) var forwardHistory: [HistoryEntry] = []

    /// The entry last recorded, so changes made by `goBack()` and `goForward()` aren't recorded again.
    @ObservationIgnored private var recordedEntry: HistoryEntry?

    private static let historyLimit = 100

    var canGoBack: Bool { !backHistory.isEmpty }
    var canGoForward: Bool { !forwardHistory.isEmpty }

    /// Records the current entry after a change. Call it once per view update, so that the
    /// several properties a `show(…)` call sets make a single step.
    func recordHistoryEntry() {
        let current = historyEntry
        guard current != recordedEntry else { return }
        if let recordedEntry {
            backHistory.append(recordedEntry)
            if backHistory.count > Self.historyLimit {
                backHistory.removeFirst()
            }
        }
        forwardHistory.removeAll()
        recordedEntry = current
    }

    func goBack() {
        guard let previous = backHistory.popLast() else { return }
        forwardHistory.append(historyEntry)
        recordedEntry = previous
        historyEntry = previous
    }

    func goForward() {
        guard let next = forwardHistory.popLast() else { return }
        backHistory.append(historyEntry)
        recordedEntry = next
        historyEntry = next
    }

    private enum Keys {
        static let gameLanguage = "gameLanguage"
        static let hideEmptySections = "hideEmptySections"
        static let sortFilterListsAlphabetically = "sortFilterListsAlphabetically"
    }
}
