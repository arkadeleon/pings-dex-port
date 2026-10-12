//
//  WeaponDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The stats every weapon class shares, its sharpness, upgrade links and crafting materials.
struct WeaponDetailView: View {
    let weaponID: Weapon.ID

    @Environment(AppModel.self) private var model

    @State private var detail: WeaponDetail?
    @State private var parent: Weapon?
    @State private var upgrades: [Weapon] = []
    @State private var produceMaterials: [WeaponMaterial] = []
    @State private var upgradeMaterials: [WeaponMaterial] = []
    @State private var specifics: WeaponSpecifics?
    @State private var ammo: [WeaponAmmo] = []
    @State private var melodies: [HornMelody] = []
    /// Localized special attack names (`ID_Wpn_SpAtk`), keyed by stat ID.
    @State private var specialAttackNames: [Int: String] = [:]
    /// Handicraft level 0–2, like the Windows app's sharpness radio buttons.
    @State private var handicraft = 0

    var body: some View {
        Form {
            if let detail {
                let weapon = detail.weapon
                Section {
                    IconRow(iconName: weapon.iconName, title: weapon.name)
                        .font(.title3)
                }

                Section {
                    StatRow(LocalizedStringResource("Attack", table: "Dex"), value: weapon.attack)
                    StatRow(LocalizedStringResource("Affinity", table: "Dex"),
                            value: weapon.affinity.formatted(.percent.sign(strategy: weapon.affinity == 0 ? .automatic : .always())))
                    StatRow(title: LocalizedStringResource("SpAtk", table: "Dex")) {
                        specialAttacks(weapon.specialAttacks)
                    }
                    if detail.defense != 0 {
                        StatRow(LocalizedStringResource("Defense", table: "Dex"), value: detail.defense)
                    }
                    StatRow(title: LocalizedStringResource("Slot", table: "Dex")) {
                        SlotBadge(slots: weapon.slots)
                    }
                    StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
                        RarityBadge(rarity: weapon.rarity)
                    }
                }

                if let sharpness = detail.sharpness(handicraft: handicraft) {
                    Section {
                        if detail.handicraftExtends {
                            Picker("Handicraft", selection: $handicraft) {
                                Text(verbatim: "+0").tag(0)
                                Text(verbatim: "+1").tag(1)
                                Text(verbatim: "+2").tag(2)
                            }
                            .pickerStyle(.segmented)
                        }
                        SharpnessBar(segments: sharpness.segments, maximum: Sharpness.maximumLength)
                    } header: {
                        Text("Sharpness", tableName: "Dex")
                    }
                }

                if let specifics {
                    WeaponSpecificsSections(
                        type: WeaponType(rawValue: weapon.typeID),
                        specifics: specifics,
                        ammo: ammo,
                        melodies: melodies
                    )
                }

                if parent != nil || !upgrades.isEmpty {
                    Section {
                        if let parent {
                            weaponLink(parent, label: Text("Upgrades From"))
                        }
                        ForEach(upgrades) { upgrade in
                            weaponLink(upgrade, label: Text("Upgrade", tableName: "Dex"))
                        }
                    } header: {
                        Text("WeaponTree", tableName: "Dex")
                    }
                }

                materialSection(
                    produceMaterials,
                    title: Text("Produce", tableName: "Dex"),
                    price: detail.producePrice
                )
                materialSection(
                    upgradeMaterials,
                    title: Text("Upgrade", tableName: "Dex"),
                    price: detail.upgradePrice
                )
            }
        }
        .formStyle(.grouped)
        .navigationTitle(detail.map { Text($0.weapon.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(weaponID: weaponID, language: model.gameLanguage)) {
            await load()
        }
    }

    private struct TaskKey: Equatable {
        let weaponID: Weapon.ID
        let language: GameLanguage
    }

    @ViewBuilder
    private func specialAttacks(_ attacks: [Weapon.SpecialAttack]) -> some View {
        if attacks.isEmpty {
            Text("NoSpAtk", tableName: "Dex")
                .foregroundStyle(.secondary)
        } else {
            HStack(spacing: 8) {
                ForEach(attacks, id: \.self) { attack in
                    HStack(spacing: 4) {
                        ElementIcon(statID: attack.statID)
                        Text(verbatim: "\(specialAttackNames[attack.statID] ?? "") \(attack.value)")
                    }
                }
            }
        }
    }

    private func weaponLink(_ weapon: Weapon, label: Text) -> some View {
        Button {
            model.selectedWeaponID = weapon.id
        } label: {
            IconRow(iconName: weapon.iconName, title: weapon.name) {
                label
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func materialSection(_ materials: [WeaponMaterial], title: Text, price: Int) -> some View {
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
                if price > 0 {
                    LabeledContent {
                        Text(verbatim: "\(price.formatted())z")
                            .monospacedDigit()
                    } label: {
                        Text("Price")
                    }
                }
            } header: {
                title
            }
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        detail = try? await WeaponDetail.find(weaponID, in: database, language: language)
        if let parentID = WeaponTree.parent(of: weaponID) {
            parent = (try? await Weapon.find([parentID], in: database, language: language))?.first
        } else {
            parent = nil
        }
        upgrades = (try? await Weapon.find(WeaponTree.upgrades[weaponID] ?? [], in: database, language: language)) ?? []
        specifics = try? await WeaponSpecifics.find(weaponID, in: database, language: language)
        ammo = (try? await WeaponAmmo.all(for: weaponID, in: database, language: language)) ?? []
        melodies = (try? await HornMelody.all(for: weaponID, in: database, language: language)) ?? []
        produceMaterials = (try? await WeaponMaterial.all(.produce, for: weaponID, in: database, language: language)) ?? []
        upgradeMaterials = (try? await WeaponMaterial.all(.upgrade, for: weaponID, in: database, language: language)) ?? []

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
