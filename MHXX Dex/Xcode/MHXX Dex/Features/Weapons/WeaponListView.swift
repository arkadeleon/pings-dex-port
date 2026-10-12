//
//  WeaponListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// One weapon class's upgrade trees (the Windows app's weapon form `t`, left-hand tree).
///
/// While a filter is active the matches are listed flat, like the Windows app's filtered grid.
struct WeaponListView: View {
    @Bindable var state: WeaponListState
    @Binding var selection: Weapon.ID?

    @Environment(AppModel.self) private var model

    @State private var weapons: [Weapon] = []
    @State private var nodes: [WeaponNode] = []
    @State private var loadError: DatabaseError?
    @State private var specialAttackNames: [Int: String] = [:]

    private var filteredWeapons: [Weapon] {
        weapons.filter { weapon in
            state.rarities.contains(weapon.rarity)
                && state.slots.contains(weapon.slots)
                && (!state.fullyUpgradedOnly || weapon.upgradeCount == 0)
                && (weapon.specialAttacks.isEmpty
                    ? state.specialAttacks.contains(0)
                    : weapon.specialAttacks.contains { state.specialAttacks.contains($0.statID) })
        }
    }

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
                if state.isFiltering {
                    ForEach(filteredWeapons) { weapon in
                        WeaponRow(weapon: weapon)
                    }
                } else {
                    OutlineGroup(nodes, children: \.children) { node in
                        WeaponRow(weapon: node.weapon)
                    }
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
            } else if state.isFiltering && filteredWeapons.isEmpty && !weapons.isEmpty {
                ContentUnavailableView("No Matching Weapons", systemImage: "line.3.horizontal.decrease.circle")
            }
        }
        .toolbar {
            ToolbarItem {
                Menu {
                    FilterMenu(
                        title: LocalizedStringResource("Rare", table: "Dex"),
                        options: (1...11).map { FilterOption(id: $0, title: "\($0)") },
                        selection: $state.rarities
                    )
                    FilterMenu(
                        title: LocalizedStringResource("SpAtk", table: "Dex"),
                        options: specialAttackOptions,
                        selection: $state.specialAttacks
                    )
                    FilterMenu(
                        title: LocalizedStringResource("Slot", table: "Dex"),
                        options: (0...3).map { FilterOption(id: $0, title: "\($0)") },
                        selection: $state.slots
                    )
                    Toggle(isOn: $state.fullyUpgradedOnly) {
                        Text("FullyUpgraded", tableName: "Dex")
                    }
                    Divider()
                    Button("Reset Filters", systemImage: "arrow.counterclockwise") {
                        state.resetFilters()
                    }
                    .disabled(!state.isFiltering)
                } label: {
                    Label {
                        Text("Filter", tableName: "Dex")
                    } icon: {
                        Image(systemName: state.isFiltering
                              ? "line.3.horizontal.decrease.circle.fill"
                              : "line.3.horizontal.decrease.circle")
                    }
                }
            }
        }
        .navigationTitle(Text(model.selectedWeaponType.title))
        .task(id: TaskKey(type: model.selectedWeaponType, language: model.gameLanguage)) {
            await load()
        }
    }

    private var specialAttackOptions: [FilterOption<Int>] {
        [FilterOption(id: 0, title: String(localized: "NoSpAtk", table: "Dex"))]
            + (1...9).map { FilterOption(id: $0, title: specialAttackNames[$0] ?? "\($0)", iconName: String(format: "Stat_%02d", $0)) }
    }

    private struct TaskKey: Equatable {
        let type: WeaponType
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        do {
            weapons = try await Weapon.all(of: model.selectedWeaponType, in: database, language: language)
            nodes = WeaponTree.nodes(for: weapons)
            loadError = nil
        } catch {
            weapons = []
            nodes = []
            loadError = error
        }

        let rows = (try? await database.rows(
            "SELECT Wpn_SpAtk_ID, \(language.column(prefix: "Wpn_SpAtk_")) AS Name FROM ID_Wpn_SpAtk WHERE Wpn_SpAtk_ID > 0"
        )) ?? []
        specialAttackNames = Dictionary(uniqueKeysWithValues: rows.compactMap { row in
            guard let id = try? row.int("Wpn_SpAtk_ID"), let name = try? row.string("Name") else {
                return nil
            }
            return (id, name)
        })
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
