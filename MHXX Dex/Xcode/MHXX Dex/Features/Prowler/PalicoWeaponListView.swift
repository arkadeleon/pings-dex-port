//
//  PalicoWeaponListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import SwiftUI

/// The Palico weapon list (the Windows app's form `g`).
struct PalicoWeaponListView: View {
    @Bindable var state: PalicoWeaponListState
    @Binding var selection: PalicoWeapon.ID?

    @Environment(AppModel.self) private var model

    @State private var weapons: [PalicoWeapon] = []
    @State private var loadError: DatabaseError?

    private var isFiltering: Bool {
        state.parts.count < PalicoWeaponPart.allCases.count
    }

    private var filteredWeapons: [PalicoWeapon] {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        return weapons.filter { weapon in
            state.parts.contains(weapon.part) && (query.isEmpty || weapon.name.localizedStandardContains(query))
        }
    }

    var body: some View {
        let weapons = filteredWeapons
        List(weapons, selection: $selection) { weapon in
            PalicoWeaponRow(weapon: weapon)
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Palico Weapons", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if weapons.isEmpty && !self.weapons.isEmpty {
                if state.searchText.isEmpty {
                    ContentUnavailableView("No Matching Weapons", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: state.searchText)
                }
            }
        }
        .searchable(text: $state.searchText)
        .toolbar {
            ToolbarItem {
                Menu {
                    FilterMenu(
                        title: LocalizedStringResource("Part", table: "Dex"),
                        options: PalicoWeaponPart.allCases.map {
                            FilterOption(id: $0, title: String(localized: $0.title), iconName: $0.iconName)
                        },
                        selection: $state.parts
                    )
                    Divider()
                    Button("Reset Filters", systemImage: "arrow.counterclockwise") {
                        state.parts = Set(PalicoWeaponPart.allCases)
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
        .navigationTitle(Text(Module.palicoWeapon.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            weapons = try await PalicoWeapon.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}

/// Name, type, sharpness, special attack, melee attack and rarity.
private struct PalicoWeaponRow: View {
    let weapon: PalicoWeapon

    var body: some View {
        IconRow(iconName: weapon.iconName, title: weapon.name, subtitle: weapon.type) {
            HStack(spacing: 8) {
                if let specialAttackID = weapon.specialAttackID {
                    ElementIcon(statID: specialAttackID)
                }
                PalicoSharpnessBar(sharpness: weapon.sharpness)
                Text(weapon.melee.attack, format: .number)
                    .monospacedDigit()
                    .accessibilityLabel(Text("\(Text("DirectAtk", tableName: "Dex")) \(weapon.melee.attack)"))
                RarityBadge(rarity: weapon.rarity)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }
}

/// A Palico weapon's single sharpness level, drawn like the Windows app's 35 × 10 bar in the
/// hunter gauge's colors. The gray frame is the port's, so white stays visible.
struct PalicoSharpnessBar: View {
    let sharpness: PalicoSharpness

    var body: some View {
        let colors = SharpnessBar.colors
        (colors.indices.contains(sharpness.level - 1) ? colors[sharpness.level - 1] : Color.clear)
            .frame(width: 35, height: 10)
            .padding(1)
            .background(SharpnessBar.background)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Sharpness", tableName: "Dex"))
            .accessibilityValue(Text(sharpness.title))
    }
}
