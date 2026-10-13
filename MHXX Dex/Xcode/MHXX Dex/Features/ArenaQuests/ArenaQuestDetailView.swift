//
//  ArenaQuestDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// An arena quest's details, monsters, five gear sets and rewards (the Windows app's arena form `h`).
struct ArenaQuestDetailView: View {
    let questID: ArenaQuest.ID
    @Bindable var state: ArenaQuestListState

    @Environment(AppModel.self) private var model

    @State private var quest: ArenaQuest?
    @State private var monsters: [Monster] = []
    @State private var weapons: [ArenaEquipment] = []
    @State private var armor: [ArenaEquipment] = []
    @State private var boxItems: [ArenaBoxItem] = []
    @State private var rewards: [ArenaReward] = []

    var body: some View {
        Form {
            if let quest {
                Section {
                    IconRow(iconName: quest.iconName, title: quest.name)
                        .font(.title3)
                    Button {
                        model.show(location: quest.locationID)
                    } label: {
                        StatRow(title: LocalizedStringResource("Location", table: "Dex")) {
                            HStack(spacing: 4) {
                                Text(quest.location)
                                Image(systemName: "chevron.forward")
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    StatRow(LocalizedStringResource("Player", table: "Dex"), value: quest.players)
                    StatRow(LocalizedStringResource("Reward", table: "Dex"), value: quest.reward)
                }

                Section {
                    LabeledContent {
                        Text(quest.timeS).monospacedDigit()
                    } label: {
                        Text(verbatim: "S")
                    }
                    LabeledContent {
                        Text(quest.timeA).monospacedDigit()
                    } label: {
                        Text(verbatim: "A")
                    }
                    LabeledContent {
                        Text(quest.timeB).monospacedDigit()
                    } label: {
                        Text(verbatim: "B")
                    }
                } header: {
                    Text("Time", tableName: "Dex")
                }

                if !monsters.isEmpty || !model.hideEmptySections {
                    Section {
                        ForEach(Array(monsters.enumerated()), id: \.offset) { _, monster in
                            Button {
                                model.show(monster: monster.id)
                            } label: {
                                IconRow(iconName: monster.iconName, title: monster.name) {
                                    Image(systemName: "chevron.forward")
                                        .foregroundStyle(.tertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("Monster", tableName: "Dex")
                    }
                }

                gearSetSections(isPalico: quest.isPalico)

                if !rewards.isEmpty || !model.hideEmptySections {
                    Section {
                        ForEach(rewards) { reward in
                            itemLink(reward.itemID, iconName: reward.itemIconName, name: reward.itemName,
                                     value: "×\(reward.quantity)  \(reward.chance.formatted(.percent.precision(.fractionLength(0...1))))")
                        }
                    } header: {
                        Text("Reward", tableName: "Dex")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(quest.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(questID: questID, language: model.gameLanguage)) {
            await load()
        }
    }

    /// A segmented picker replaces the Windows app's five side-by-side panels (`_Panel_A`…`E`).
    @ViewBuilder
    private func gearSetSections(isPalico: Bool) -> some View {
        let set = state.gearSet.rawValue
        let weapons = weapons.filter { $0.gearSet == set }
        let armor = armor.filter { $0.gearSet == set }
        let boxItems = boxItems.filter { $0.gearSet == set }

        Section {
            Picker(selection: $state.gearSet) {
                ForEach(ArenaGearSet.allCases) { gearSet in
                    Text(verbatim: gearSet.rawValue).tag(gearSet)
                }
            } label: {
                Text("Gear Set")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        } header: {
            Text(isPalico ? "Palico Gear Set" : "Gear Set")
        }

        if !weapons.isEmpty || !model.hideEmptySections {
            Section {
                ForEach(weapons) { weapon in
                    equipmentRow(weapon) {
                        if isPalico {
                            model.show(palicoWeapon: weapon.equipmentID)
                        } else if let type = WeaponType(rawValue: weapon.category) {
                            model.show(weapon: weapon.equipmentID, type: type)
                        }
                    }
                }
            } header: {
                Text("Weapon", tableName: "Dex")
            }
        }

        if !armor.isEmpty || !model.hideEmptySections {
            Section {
                ForEach(armor) { piece in
                    equipmentRow(piece) {
                        if isPalico {
                            model.show(palicoArmor: piece.equipmentID)
                        } else {
                            model.show(armor: piece.equipmentID)
                        }
                    }
                }
            } header: {
                Text("Armor", tableName: "Dex")
            }
        }

        if !boxItems.isEmpty || !model.hideEmptySections {
            Section {
                ForEach(boxItems) { item in
                    itemLink(item.itemID, iconName: item.itemIconName, name: item.itemName, value: "×\(item.quantity)")
                }
            } header: {
                Text("Item Box")
            }
        }
    }

    /// Like form `h`'s cell-click handler, Palico gear opens the Palico weapon or armor page and
    /// hunter gear opens the weapon or armor page.
    private func equipmentRow(_ equipment: ArenaEquipment, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            IconRow(iconName: equipment.iconName, title: equipment.name) {
                RarityBadge(rarity: equipment.rarity)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func itemLink(_ itemID: Item.ID, iconName: String, name: String, value: String) -> some View {
        Button {
            model.show(item: itemID)
        } label: {
            IconRow(iconName: iconName, title: name) {
                Text(verbatim: value)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private struct TaskKey: Equatable {
        let questID: ArenaQuest.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        guard let quest = try? await ArenaQuest.find(questID, in: database, language: language) else {
            self.quest = nil
            return
        }
        self.quest = quest
        var monsters: [Monster] = []
        // Slots hold −1 when empty.
        for id in quest.monsterIDs where id > 0 {
            if let monster = try? await Monster.find(id, in: database, language: language) {
                monsters.append(monster)
            }
        }
        self.monsters = monsters
        weapons = (try? await ArenaEquipment.all(.weapon, for: quest, in: database, language: language)) ?? []
        armor = (try? await ArenaEquipment.all(.armor, for: quest, in: database, language: language)) ?? []
        boxItems = (try? await ArenaBoxItem.all(for: questID, in: database, language: language)) ?? []
        rewards = (try? await ArenaReward.all(for: questID, in: database, language: language)) ?? []
    }
}
