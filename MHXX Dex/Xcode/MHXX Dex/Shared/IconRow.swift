//
//  IconRow.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// A list row with a game icon, a title, an optional subtitle and trailing accessories.
struct IconRow<Trailing: View>: View {
    let iconName: String?
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            if let iconName {
                GameIcon(iconName, size: 24)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .accessibilityElement(children: .combine)
    }
}

extension IconRow where Trailing == EmptyView {
    init(iconName: String?, title: String, subtitle: String? = nil) {
        self.init(iconName: iconName, title: title, subtitle: subtitle) {
            EmptyView()
        }
    }
}

#Preview {
    List {
        IconRow(iconName: "Itm_0001", title: "Book of Combos 1")
        IconRow(iconName: "Wpn_0101", title: "Buster Sword I", subtitle: "Great Sword") {
            RarityBadge(rarity: 1)
        }
    }
}
