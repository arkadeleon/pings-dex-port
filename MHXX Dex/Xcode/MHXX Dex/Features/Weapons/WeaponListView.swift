//
//  WeaponListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// One weapon class's upgrade trees (the Windows app's weapon form `t`, left-hand tree).
struct WeaponListView: View {
    @Binding var selection: Weapon.ID?

    @Environment(AppModel.self) private var model

    @State private var nodes: [WeaponNode] = []
    @State private var loadError: DatabaseError?

    var body: some View {
        @Bindable var model = model

        List(selection: $selection) {
            Section {
                Picker(selection: $model.selectedWeaponType) {
                    ForEach(WeaponType.allCases) { type in
                        Label {
                            Text(type.title)
                        } icon: {
                            GameIcon(type.iconName)
                        }
                        .tag(type)
                    }
                } label: {
                    Text("TypeLabel", tableName: "Dex")
                }
            }

            Section {
                OutlineGroup(nodes, children: \.children) { node in
                    WeaponRow(weapon: node.weapon)
                }
            }
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Weapons", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            }
        }
        .navigationTitle(Text(model.selectedWeaponType.title))
        .task(id: TaskKey(type: model.selectedWeaponType, language: model.gameLanguage)) {
            await load()
        }
    }

    private struct TaskKey: Equatable {
        let type: WeaponType
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            let weapons = try await Weapon.all(of: model.selectedWeaponType, in: database, language: model.gameLanguage)
            nodes = WeaponTree.nodes(for: weapons)
            loadError = nil
        } catch {
            nodes = []
            loadError = error
        }
    }
}

/// Name, attack, element, slots and rarity.
private struct WeaponRow: View {
    let weapon: Weapon

    var body: some View {
        IconRow(iconName: weapon.iconName, title: weapon.name) {
            HStack(spacing: 8) {
                Text(weapon.attack, format: .number)
                    .monospacedDigit()
                    .accessibilityLabel(Text("\(Text("Attack", tableName: "Dex")) \(weapon.attack)"))
                ForEach(weapon.specialAttacks, id: \.self) { special in
                    HStack(spacing: 2) {
                        ElementIcon(statID: special.statID)
                        Text(special.value, format: .number)
                            .monospacedDigit()
                    }
                }
                if weapon.affinity != 0 {
                    Text(weapon.affinity, format: .percent.sign(strategy: .always()))
                        .monospacedDigit()
                        .foregroundStyle(weapon.affinity > 0 ? Color.green : Color.red)
                        .accessibilityLabel(Text("\(Text("Affinity", tableName: "Dex")) \(weapon.affinity.formatted(.percent))"))
                }
                SlotBadge(slots: weapon.slots)
                RarityBadge(rarity: weapon.rarity)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }
}
