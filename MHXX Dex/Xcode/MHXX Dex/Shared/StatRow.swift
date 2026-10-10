//
//  StatRow.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// A label–value row for detail screens, e.g. "Attack  1,200".
struct StatRow<Value: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder var value: Value

    var body: some View {
        LabeledContent {
            value
                .monospacedDigit()
        } label: {
            Text(title)
        }
    }
}

extension StatRow where Value == Text {
    init(_ title: LocalizedStringResource, value: String) {
        self.init(title: title) {
            Text(value)
        }
    }

    init(_ title: LocalizedStringResource, value: Int) {
        self.init(title: title) {
            Text(value, format: .number)
        }
    }
}

#Preview {
    Form {
        StatRow(LocalizedStringResource("Attack", table: "Dex"), value: 1200)
        StatRow(LocalizedStringResource("Affinity", table: "Dex"), value: "15%")
        StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
            RarityBadge(rarity: 6)
        }
    }
}
