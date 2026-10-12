//
//  QuestDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// A quest's details, monsters and reward tables (the Windows app's quest form `c`).
struct QuestDetailView: View {
    let questID: Quest.ID

    @Environment(AppModel.self) private var model

    @State private var quest: Quest?
    @State private var monsters: [Monster] = []
    @State private var rewards: [QuestReward] = []

    var body: some View {
        Form {
            if let quest {
                Section {
                    IconRow(iconName: quest.iconName, title: quest.name) {
                        if quest.isTalk {
                            GameIcon("QstIcon_8")
                                .accessibilityLabel(Text("Starts from a Conversation"))
                        }
                    }
                    .font(.title3)
                    if let key = quest.key {
                        StatRow(LocalizedStringResource("Key", table: "Dex"), value: key)
                    }
                    StatRow(LocalizedStringResource("Level", table: "Dex"), value: quest.level)
                    StatRow(LocalizedStringResource("TypeLabel", table: "Dex"), value: quest.type)
                    StatRow(LocalizedStringResource("Location", table: "Dex"), value: quest.location)
                    StatRow(LocalizedStringResource("Time", table: "Dex"), value: quest.timeLimit)
                    StatRow(LocalizedStringResource("ContractFee", table: "Dex"), value: Self.amount(quest.fee))
                }

                Section {
                    Text(quest.goal)
                    StatRow(LocalizedStringResource("Reward", table: "Dex"), value: Self.amount(quest.reward))
                    StatRow("HRP", value: Self.amount(quest.hunterRankPoints))
                } header: {
                    Text("Objective", tableName: "Dex")
                }

                if let subGoal = quest.subGoal {
                    Section {
                        Text(subGoal)
                        StatRow(LocalizedStringResource("Reward", table: "Dex"), value: Self.amount(quest.subReward))
                        StatRow("HRP", value: Self.amount(quest.subHunterRankPoints))
                    } header: {
                        Text("SubQuestReward", tableName: "Dex")
                    }
                }

                if !monsters.isEmpty || !model.hideEmptySections {
                    Section {
                        ForEach(Array(monsters.enumerated()), id: \.offset) { _, monster in
                            if (1...Monster.maximumListedID).contains(monster.id) {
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
                            } else {
                                IconRow(iconName: monster.iconName, title: monster.name)
                            }
                        }
                    } header: {
                        Text("Monster", tableName: "Dex")
                    }
                }

                ForEach(QuestRewardLine.allCases) { line in
                    let items = rewards.filter { $0.line == line }
                    if !items.isEmpty || !model.hideEmptySections {
                        Section {
                            ForEach(items) { reward in
                                Button {
                                    model.show(item: reward.itemID)
                                } label: {
                                    IconRow(iconName: reward.itemIconName, title: reward.itemName) {
                                        Text(verbatim: "×\(reward.quantity)  \(reward.chance.formatted(.percent.precision(.fractionLength(0))))")
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            Text(line.title)
                        }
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

    private struct TaskKey: Equatable {
        let questID: Quest.ID
        let language: GameLanguage
    }

    /// The Windows app's `#,##0;-#,##0;-` format: zero shows as "-".
    private static func amount(_ value: Int) -> String {
        value == 0 ? "-" : value.formatted()
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        let quest = try? await Quest.find(questID, in: database, language: language)
        self.quest = quest
        var monsters: [Monster] = []
        // Slots hold −1 when empty; 0 is "Deliver" and 130 "Unstable", shown but not linked.
        // A monster can fill several slots (e.g. two of the same in one hunt).
        for id in quest?.monsterIDs ?? [] where id >= 0 {
            if let monster = try? await Monster.find(id, in: database, language: language) {
                monsters.append(monster)
            }
        }
        self.monsters = monsters
        rewards = (try? await QuestReward.all(for: questID, in: database, language: language)) ?? []
    }
}
