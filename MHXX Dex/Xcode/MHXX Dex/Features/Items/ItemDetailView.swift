//
//  ItemDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// An item's details: the header plus the 16 grids of the Windows app's item form.
struct ItemDetailView: View {
    let itemID: Item.ID

    @Environment(AppModel.self) private var model

    @State private var item: Item?
    @State private var sections: [ItemDetailSection: [ItemDetailRow]] = [:]

    var body: some View {
        Form {
            if let item {
                Section {
                    IconRow(iconName: item.iconName, title: item.name)
                        .font(.title3)
                }
                Section {
                    StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
                        RarityBadge(rarity: item.rarity)
                    }
                    StatRow("Carry Limit", value: item.carryLimit)
                    StatRow(LocalizedStringResource("SellPx", table: "Dex"), value: item.sellPrice)
                    StatRow(LocalizedStringResource("BuyPx", table: "Dex"), value: item.buyPrice)
                }
            }

            ForEach(ItemDetailSection.allCases) { section in
                let rows = sections[section] ?? []
                if !rows.isEmpty || !model.hideEmptySections {
                    Section {
                        ForEach(rows) { row in
                            if let monsterID = row.monsterID {
                                Button {
                                    model.show(monster: monsterID)
                                } label: {
                                    rowContent(row)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else if let questID = row.questID {
                                Button {
                                    model.show(quest: questID)
                                } label: {
                                    rowContent(row)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else if let locationID = row.locationID {
                                Button {
                                    model.show(location: locationID)
                                } label: {
                                    rowContent(row)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else if let arenaQuestID = row.arenaQuestID {
                                Button {
                                    model.show(arenaQuest: arenaQuestID)
                                } label: {
                                    rowContent(row)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else if let weaponID = row.palicoWeaponID {
                                Button {
                                    model.show(palicoWeapon: weaponID)
                                } label: {
                                    rowContent(row)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else if let armorID = row.palicoArmorID {
                                Button {
                                    model.show(palicoArmor: armorID)
                                } label: {
                                    rowContent(row)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else {
                                rowContent(row)
                            }
                        }
                    } header: {
                        Text(section.title)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(item.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(itemID: itemID, language: model.gameLanguage)) {
            await load()
        }
    }

    private func rowContent(_ row: ItemDetailRow) -> some View {
        IconRow(iconName: row.iconName, title: row.title, subtitle: row.subtitle) {
            if let value = row.value {
                Text(value)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    private struct TaskKey: Equatable {
        let itemID: Item.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        item = try? await Item.find(itemID, in: database, language: language)

        var loaded: [ItemDetailSection: [ItemDetailRow]] = [:]
        for section in ItemDetailSection.allCases {
            loaded[section] = (try? await ItemDetailQuery.rows(
                for: section, itemID: itemID, in: database, language: language
            )) ?? []
        }
        sections = loaded
    }
}

extension ItemDetailSection {
    var title: LocalizedStringResource {
        switch self {
        case .combination: "Combination"
        case .usedInCombination: "Used in Combinations"
        case .veggieElderGet: "Veggie Elder: Get"
        case .veggieElderTrade: "Veggie Elder: Trade"
        case .gathering: "Gathering"
        case .monster: "Monsters"
        case .quest: "Quest Rewards"
        case .huntersForHire: "Hunters for Hire Rewards"
        case .arenaQuest: "Arena Quest Rewards"
        case .meownsterHunters: "Meownster Hunters"
        case .weapon: "Weapons"
        case .armor: "Armor"
        case .decoration: "Decorations"
        case .palicoWeapon: "Palico Weapons"
        case .palicoArmor: "Palico Armor"
        case .kinsect: "Kinsects"
        }
    }
}
