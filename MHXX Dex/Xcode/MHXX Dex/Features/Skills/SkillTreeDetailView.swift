//
//  SkillTreeDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// A skill tree's skills, and the armor and decorations that give its points.
struct SkillTreeDetailView: View {
    let treeID: SkillTree.ID

    @Environment(AppModel.self) private var model

    @State private var tree: SkillTree?
    @State private var skills: [Skill] = []
    @State private var armor: [SkillTreeArmor] = []
    @State private var jewels: [SkillTreeJewel] = []

    var body: some View {
        Form {
            if let tree {
                Section {
                    Text(tree.name)
                        .font(.title3)
                }
            }

            Section {
                ForEach(skills) { skill in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(skill.name)
                                .fontWeight(.semibold)
                            Spacer()
                            Points(value: skill.points)
                        }
                        Text(skill.description)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Skill", tableName: "Dex")
            }

            if !jewels.isEmpty || !model.hideEmptySections {
                Section {
                    ForEach(jewels) { jewel in
                        Button {
                            model.show(jewel: jewel.jewelID)
                        } label: {
                            IconRow(iconName: jewel.iconName, title: jewel.name) {
                                SlotBadge(slots: jewel.slots)
                                Points(value: jewel.points)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(Module.decoration.title)
                }
            }

            if !armor.isEmpty || !model.hideEmptySections {
                Section {
                    ForEach(armor) { piece in
                        Button {
                            model.show(armor: piece.armorID)
                        } label: {
                            IconRow(iconName: piece.iconName, title: piece.name) {
                                RarityBadge(rarity: piece.rarity)
                                Points(value: piece.points)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(Module.armor.title)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(tree.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(treeID: treeID, language: model.gameLanguage)) {
            await load()
        }
    }

    private struct TaskKey: Equatable {
        let treeID: SkillTree.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        tree = try? await SkillTree.find(treeID, in: database, language: language)
        skills = (try? await Skill.all(in: treeID, database: database, language: language)) ?? []
        jewels = (try? await SkillTreeJewel.all(in: treeID, database: database, language: language)) ?? []
        armor = (try? await SkillTreeArmor.all(in: treeID, database: database, language: language)) ?? []
    }
}

/// Signed skill points; negative values in red.
private struct Points: View {
    let value: Int

    var body: some View {
        Text(value, format: .number.sign(strategy: .always()))
            .monospacedDigit()
            .frame(minWidth: 32, alignment: .trailing)
            .foregroundStyle(value < 0 ? Color.red : Color.primary)
    }
}
