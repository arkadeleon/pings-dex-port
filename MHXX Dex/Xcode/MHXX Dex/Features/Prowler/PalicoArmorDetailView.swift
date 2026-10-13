//
//  PalicoArmorDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import SwiftUI

/// A Palico armor piece's defense, resistances and materials (form `u`'s grid columns and its
/// material grid).
struct PalicoArmorDetailView: View {
    let armorID: PalicoArmor.ID

    @Environment(AppModel.self) private var model

    @State private var armor: PalicoArmor?
    @State private var materials: [PalicoMaterial] = []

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
                    StatRow(LocalizedStringResource("Defense", table: "Dex"), value: armor.defense)
                    StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
                        RarityBadge(rarity: armor.rarity)
                    }
                }

                Section {
                    HStack {
                        ForEach(Array(armor.resistances.enumerated()), id: \.offset) { index, value in
                            HStack(spacing: 4) {
                                ElementIcon(statID: index + 1)
                                PalicoResistanceValue(value: value)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                } header: {
                    Text("Resistances")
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
        let armorID: PalicoArmor.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        armor = try? await PalicoArmor.find(armorID, in: database, language: language)
        materials = (try? await PalicoMaterial.all(forArmor: armorID, in: database, language: language)) ?? []
    }
}

/// A resistance on the Windows app's color ramp (form `u`'s cell formatting): red shades for
/// −12…−1 (−7 and below share one), green shades for 1…10 (7 and above share one).
///
/// The exe paints 0 white; the port leaves it unshaded so it suits dark mode.
private struct PalicoResistanceValue: View {
    let value: Int

    var body: some View {
        Text(value, format: .number.sign(strategy: .always(includingZero: false)))
            .monospacedDigit()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(Self.color(for: value) == nil ? Color.secondary : Color.black)
            .background(Self.color(for: value) ?? .clear, in: RoundedRectangle(cornerRadius: 4))
    }

    static func color(for value: Int) -> Color? {
        let rgb: (Int, Int, Int)? = switch value {
        case -12 ... -7: (249, 92, 123)
        case -6: (254, 140, 127)
        case -5: (252, 170, 127)
        case -4: (255, 195, 127)
        case -3: (255, 255, 104)
        case -2: (255, 235, 150)
        case -1: (255, 246, 204)
        case 1: (229, 255, 229)
        case 2: (203, 255, 203)
        case 3: (172, 255, 172)
        case 4: (140, 214, 137)
        case 5: (108, 184, 105)
        case 6: (46, 163, 49)
        case 7...10: (35, 144, 38)
        default: nil
        }
        return rgb.map { Color(red: Double($0.0) / 255, green: Double($0.1) / 255, blue: Double($0.2) / 255) }
    }
}
