//
//  PalicoWeaponDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import SwiftUI

/// A Palico weapon's stats, melee and ranged attacks, and materials (form `g`'s grid columns and
/// its material grid).
struct PalicoWeaponDetailView: View {
    let weaponID: PalicoWeapon.ID

    @Environment(AppModel.self) private var model

    @State private var weapon: PalicoWeapon?
    @State private var materials: [PalicoMaterial] = []
    /// The localized special attack name (`ID_Wpn_SpAtk`), if the weapon has one.
    @State private var specialAttackName: String?

    var body: some View {
        Form {
            if let weapon {
                Section {
                    IconRow(iconName: weapon.iconName, title: weapon.name)
                        .font(.title3)
                }

                Section {
                    StatRow(title: LocalizedStringResource("Part", table: "Dex")) {
                        Text(weapon.part.title)
                    }
                    StatRow(LocalizedStringResource("TypeLabel", table: "Dex"), value: weapon.type)
                    StatRow(title: LocalizedStringResource("Sharpness", table: "Dex")) {
                        PalicoSharpnessBar(sharpness: weapon.sharpness)
                    }
                    // The Windows app formats defense as `+0;-0;-`.
                    if weapon.defense != 0 {
                        StatRow(LocalizedStringResource("Defense", table: "Dex"),
                                value: weapon.defense.formatted(.number.sign(strategy: .always())))
                    }
                    StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
                        RarityBadge(rarity: weapon.rarity)
                    }
                }

                attackSection(weapon.melee, title: LocalizedStringResource("DirectAtk", table: "Dex"), specialAttackID: weapon.specialAttackID)
                attackSection(weapon.ranged, title: LocalizedStringResource("IndirectAtk", table: "Dex"), specialAttackID: weapon.specialAttackID)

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
                        if weapon.price > 0 {
                            LabeledContent {
                                Text(verbatim: "\(weapon.price.formatted())z")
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
        .navigationTitle(weapon.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(weaponID: weaponID, language: model.gameLanguage)) {
            await load()
        }
    }

    /// Attack, affinity and special attack, like the Windows app's three columns per attack.
    private func attackSection(_ attack: PalicoWeapon.Attack, title: LocalizedStringResource, specialAttackID: Int?) -> some View {
        Section {
            StatRow(LocalizedStringResource("Attack", table: "Dex"), value: attack.attack)
            StatRow(LocalizedStringResource("Affinity", table: "Dex"),
                    value: attack.affinity.formatted(.percent.sign(strategy: attack.affinity == 0 ? .automatic : .always())))
            StatRow(title: LocalizedStringResource("SpAtk", table: "Dex")) {
                if let specialAttackID {
                    HStack(spacing: 4) {
                        ElementIcon(statID: specialAttackID)
                        Text(verbatim: "\(specialAttackName ?? "") \(attack.specialAttackPoints)")
                    }
                } else {
                    Text("NoSpAtk", tableName: "Dex")
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text(title)
        }
    }

    private struct TaskKey: Equatable {
        let weaponID: PalicoWeapon.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        weapon = try? await PalicoWeapon.find(weaponID, in: database, language: language)
        materials = (try? await PalicoMaterial.all(forWeapon: weaponID, in: database, language: language)) ?? []
        if let specialAttackID = weapon?.specialAttackID {
            let row = try? await database.rows(
                "SELECT \(language.column(prefix: "Wpn_SpAtk_")) AS Name FROM ID_Wpn_SpAtk WHERE Wpn_SpAtk_ID = ?",
                [SQLValue(specialAttackID)]
            ).first
            specialAttackName = try? row?.string("Name")
        } else {
            specialAttackName = nil
        }
    }
}
