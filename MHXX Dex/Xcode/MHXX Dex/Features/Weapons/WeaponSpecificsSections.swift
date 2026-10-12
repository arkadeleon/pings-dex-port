//
//  WeaponSpecificsSections.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The weapon detail sections that only some classes have: shells, phials, kinsects,
/// horn notes and melodies, bowgun stats and ammo, bow shots and coatings.
struct WeaponSpecificsSections: View {
    let type: WeaponType?
    let specifics: WeaponSpecifics
    let ammo: [WeaponAmmo]
    let melodies: [HornMelody]

    var body: some View {
        if hasStats {
            Section {
                if let shot = specifics.gunlanceShot {
                    StatRow(LocalizedStringResource("ShotType", table: "Dex"), value: shot)
                }
                if let phial = specifics.phial {
                    StatRow(LocalizedStringResource("Phial", table: "Dex"), value: phial)
                }
                if let kinsectType = specifics.kinsectType {
                    StatRow(LocalizedStringResource("Kinsect", table: "Dex"), value: kinsectType)
                }
                if !specifics.hornNotes.isEmpty {
                    StatRow(title: LocalizedStringResource("HornNote", table: "Dex")) {
                        HornNotes(notes: specifics.hornNotes)
                    }
                }
                if let reload = specifics.reloadSpeed {
                    StatRow(LocalizedStringResource("ReloadSpd", table: "Dex"), value: reload)
                }
                if let recoil = specifics.recoil {
                    StatRow(LocalizedStringResource("Recoil", table: "Dex"), value: recoil)
                }
                if let deviation = specifics.deviation {
                    StatRow(LocalizedStringResource("Steadiness", table: "Dex"), value: deviation)
                }
                if let arcShot = specifics.arcShot {
                    StatRow(LocalizedStringResource("ArcShot", table: "Dex"), value: arcShot)
                }
                ForEach(Array(specifics.chargeShots.enumerated()), id: \.offset) { index, shot in
                    StatRow("Charge \(index + 1)", value: shot)
                }
            }
        }

        if !melodies.isEmpty {
            Section {
                ForEach(melodies) { melody in
                    LabeledContent {
                        HornNotes(notes: melody.notes)
                    } label: {
                        Text(melody.effect)
                    }
                }
            } header: {
                Text("HornSong", tableName: "Dex")
            }
        }

        if !ammo.isEmpty {
            Section {
                ForEach(ammo) { ammo in
                    AmmoRow(ammo: ammo, specialFireLabel: specialFireLabel)
                }
            } header: {
                if type == .bow {
                    Text("Coatings")
                } else {
                    Text("BowgunAmmo", tableName: "Dex")
                }
            } footer: {
                Text("\(Text("LoadQty", tableName: "Dex")) / \(Text("LoadQtyUnlock", tableName: "Dex"))")
            }
        }
    }

    private var hasStats: Bool {
        specifics.gunlanceShot != nil || specifics.phial != nil || specifics.kinsectType != nil
            || !specifics.hornNotes.isEmpty || specifics.reloadSpeed != nil || specifics.recoil != nil
            || specifics.deviation != nil || specifics.arcShot != nil || !specifics.chargeShots.isEmpty
    }

    /// Light bowguns rapid-fire; heavy bowguns crouch-fire.
    private var specialFireLabel: String {
        type == .heavyBowgun
            ? String(localized: "CrouchingFire", table: "Dex")
            : String(localized: "RapidFire", table: "Dex")
    }
}

/// Hunting horn note icons (`HHNote_n`).
private struct HornNotes: View {
    let notes: [Int]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                GameIcon("HHNote_\(note)", size: 16)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("HornNote", tableName: "Dex"))
        .accessibilityValue(Text(verbatim: notes.map(String.init).joined(separator: ", ")))
    }
}

private struct AmmoRow: View {
    let ammo: WeaponAmmo
    let specialFireLabel: String

    var body: some View {
        IconRow(iconName: ammo.iconName, title: ammo.name, subtitle: subtitle) {
            Text(verbatim: "\(quantity(ammo.loadQuantity)) / \(quantity(ammo.unlockedLoadQuantity))")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func quantity(_ value: Int) -> String {
        value > 0 ? String(value) : "-"
    }

    private var subtitle: String? {
        guard let count = ammo.specialFireQuantity else {
            return nil
        }
        let label = "\(specialFireLabel) ×\(count)"
        if let wait = ammo.rapidFireWait {
            return "\(label) · \(String(localized: "Wait", table: "Dex")) \(wait)"
        }
        return label
    }
}
