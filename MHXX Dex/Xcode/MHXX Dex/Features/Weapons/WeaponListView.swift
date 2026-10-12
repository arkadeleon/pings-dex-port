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
    @Binding var selection: Weapon.ID?

    @Environment(AppModel.self) private var model

    @State private var weapons: [Weapon] = []
    @State private var nodes: [WeaponNode] = []
    @State private var loadError: DatabaseError?
    @State private var specialAttackNames: [Int: String] = [:]

    // Filters. Every option starts selected, so nothing is filtered out.
    @State private var rarities = Set(1...11)
    /// Special attack stat IDs; 0 is "No Sp.Atk".
    @State private var specialAttacks = Set(0...9)
    @State private var slots = Set(0...3)
    @State private var fullyUpgradedOnly = false

    private var isFiltering: Bool {
        rarities != Set(1...11) || specialAttacks != Set(0...9) || slots != Set(0...3) || fullyUpgradedOnly
    }

    private var filteredWeapons: [Weapon] {
        weapons.filter { weapon in
            rarities.contains(weapon.rarity)
                && slots.contains(weapon.slots)
                && (!fullyUpgradedOnly || weapon.upgradeCount == 0)
                && (weapon.specialAttacks.isEmpty
                    ? specialAttacks.contains(0)
                    : weapon.specialAttacks.contains { specialAttacks.contains($0.statID) })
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
                if isFiltering {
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
            } else if isFiltering && filteredWeapons.isEmpty && !weapons.isEmpty {
                ContentUnavailableView("No Matching Weapons", systemImage: "line.3.horizontal.decrease.circle")
            }
        }
        .toolbar {
            ToolbarItem {
                Menu {
                    FilterMenu(
                        title: LocalizedStringResource("Rare", table: "Dex"),
                        options: (1...11).map { FilterOption(id: $0, title: "\($0)") },
                        selection: $rarities
                    )
                    FilterMenu(
                        title: LocalizedStringResource("SpAtk", table: "Dex"),
                        options: specialAttackOptions,
                        selection: $specialAttacks
                    )
                    FilterMenu(
                        title: LocalizedStringResource("Slot", table: "Dex"),
                        options: (0...3).map { FilterOption(id: $0, title: "\($0)") },
                        selection: $slots
                    )
                    Toggle(isOn: $fullyUpgradedOnly) {
                        Text("FullyUpgraded", tableName: "Dex")
                    }
                    Divider()
                    Button("Reset Filters", systemImage: "arrow.counterclockwise") {
                        rarities = Set(1...11)
                        specialAttacks = Set(0...9)
                        slots = Set(0...3)
                        fullyUpgradedOnly = false
                    }
                    .disabled(!isFiltering)
                } label: {
                    Label {
                        Text("Filter", tableName: "Dex")
                    } icon: {
                        Image(systemName: isFiltering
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
