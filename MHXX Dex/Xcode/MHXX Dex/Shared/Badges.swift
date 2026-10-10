//
//  Badges.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// The rarity of an item or piece of equipment (1–11).
///
/// The Windows app shows rarity as a plain number and defines no rarity colors, so neither does this.
struct RarityBadge: View {
    let rarity: Int

    var body: some View {
        Text(rarity, format: .number)
            .font(.caption.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.quaternary, in: Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(Text("Rare", tableName: "Dex")) \(rarity)"))
    }
}

/// Decoration slots, drawn as filled and empty circles (e.g. ◯◯— for two of three).
struct SlotBadge: View {
    let slots: Int
    var maximum = 3

    var body: some View {
        Text(verbatim: String(repeating: "◯", count: max(0, min(slots, maximum)))
            + String(repeating: "—", count: max(0, maximum - slots)))
            .font(.caption.monospaced())
            .foregroundStyle(slots > 0 ? .primary : .secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(Text("Slot", tableName: "Dex")) \(slots)"))
    }
}

/// The element or status icon for a weapon special attack or monster status
/// (`Stat_01`…`Stat_13`: fire, water, thunder, ice, dragon, poison, paralysis, sleep, blast, …).
struct ElementIcon: View {
    let statID: Int
    var size: CGFloat = 16

    var body: some View {
        if (1...13).contains(statID) {
            GameIcon(String(format: "Stat_%02d", statID), size: size)
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        HStack {
            ForEach(1...11, id: \.self) { RarityBadge(rarity: $0) }
        }
        HStack {
            ForEach(0...3, id: \.self) { SlotBadge(slots: $0) }
        }
        HStack {
            ForEach(1...9, id: \.self) { ElementIcon(statID: $0, size: 24) }
        }
    }
    .padding()
}
