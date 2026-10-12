//
//  JewelDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// A decoration recipe's slots, skill points and materials.
struct JewelDetailView: View {
    let jewelID: Jewel.ID

    @Environment(AppModel.self) private var model

    @State private var jewel: Jewel?
    @State private var materials: [JewelMaterial] = []

    var body: some View {
        Form {
            if let jewel {
                Section {
                    Button {
                        model.show(item: jewel.itemID)
                    } label: {
                        IconRow(iconName: jewel.iconName, title: jewel.name) {
                            Image(systemName: "chevron.forward")
                                .foregroundStyle(.tertiary)
                        }
                        .font(.title3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    StatRow(title: LocalizedStringResource("Slot", table: "Dex")) {
                        SlotBadge(slots: jewel.slots)
                    }
                }

                Section {
                    ForEach(jewel.skills, id: \.treeID) { skill in
                        Button {
                            model.show(skillTree: skill.treeID)
                        } label: {
                            LabeledContent {
                                Text(skill.points, format: .number.sign(strategy: .always()))
                                    .monospacedDigit()
                                    .foregroundStyle(skill.points < 0 ? Color.red : Color.primary)
                            } label: {
                                Text(skill.tree)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("SkillTree", tableName: "Dex")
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
                        if jewel.price > 0 {
                            LabeledContent {
                                Text(verbatim: "\(jewel.price.formatted())z")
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
        .navigationTitle(jewel.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(jewelID: jewelID, language: model.gameLanguage)) {
            await load()
        }
    }

    private struct TaskKey: Equatable {
        let jewelID: Jewel.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        jewel = try? await Jewel.find(jewelID, in: database, language: language)
        materials = (try? await JewelMaterial.all(for: jewelID, in: database, language: language)) ?? []
    }
}
