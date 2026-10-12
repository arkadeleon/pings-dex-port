//
//  ArmorDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// An armor piece's defense, resistances, skill points and materials.
struct ArmorDetailView: View {
    let armorID: Armor.ID

    @Environment(AppModel.self) private var model

    @State private var armor: Armor?
    @State private var skills: [ArmorSkillPoints] = []
    @State private var materials: [ArmorMaterial] = []

    var body: some View {
        Form {
            if let armor {
                Section {
                    IconRow(iconName: armor.iconName, title: armor.name)
                        .font(.title3)
                }

                Section {
                    StatRow(title: LocalizedStringResource("Part", table: "Dex")) {
                        Text(armor.part.title)
                    }
                    StatRow(title: LocalizedStringResource("BorG", table: "Dex")) {
                        Text(armor.hunterClass.title)
                    }
                    StatRow(title: LocalizedStringResource("Gender", table: "Dex")) {
                        Text(armor.gender.title)
                    }
                    StatRow(LocalizedStringResource("Defense", table: "Dex"), value: armor.defense)
                    StatRow(LocalizedStringResource("MaxDefense", table: "Dex"), value: armor.maximumDefense)
                    StatRow(title: LocalizedStringResource("Slot", table: "Dex")) {
                        SlotBadge(slots: armor.slots)
                    }
                    StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
                        RarityBadge(rarity: armor.rarity)
                    }
                }

                Section {
                    HStack {
                        ForEach(Array(armor.resistances.enumerated()), id: \.offset) { index, value in
                            HStack(spacing: 4) {
                                ElementIcon(statID: index + 1)
                                Text(value, format: .number.sign(strategy: .always(includingZero: false)))
                                    .monospacedDigit()
                                    .foregroundStyle(value < 0 ? Color.red : (value > 0 ? Color.primary : Color.secondary))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                } header: {
                    Text("Resistances")
                }

                if !skills.isEmpty || !model.hideEmptySections {
                    Section {
                        ForEach(skills) { skill in
                            Button {
                                model.show(skillTree: skill.skillTreeID)
                            } label: {
                                LabeledContent {
                                    Text(skill.points, format: .number.sign(strategy: .always()))
                                        .monospacedDigit()
                                        .foregroundStyle(skill.points < 0 ? Color.red : Color.primary)
                                } label: {
                                    Text(skill.skillTree)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("SkillTree", tableName: "Dex")
                    }
                }

                if !materials.isEmpty || !model.hideEmptySections {
                    Section {
                        ForEach(materials) { material in
                            Button {
                                model.show(item: material.itemID)
                            } label: {
                                IconRow(iconName: material.itemIconName, title: material.itemName) {
                                    Text(verbatim: "×\(material.quantity)")
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        if armor.price > 0 {
                            LabeledContent {
                                Text(verbatim: "\(armor.price.formatted())z")
                                    .monospacedDigit()
                            } label: {
                                Text("Price")
                            }
                        }
                    } header: {
                        Text("Produce", tableName: "Dex")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(armor.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(armorID: armorID, language: model.gameLanguage)) {
            await load()
        }
    }

    private struct TaskKey: Equatable {
        let armorID: Armor.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        armor = try? await Armor.find(armorID, in: database, language: language)
        skills = (try? await ArmorSkillPoints.all(for: armorID, in: database, language: language)) ?? []
        materials = (try? await ArmorMaterial.all(for: armorID, in: database, language: language)) ?? []
    }
}
