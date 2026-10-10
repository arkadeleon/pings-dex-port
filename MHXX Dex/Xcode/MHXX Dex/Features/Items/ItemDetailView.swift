//
//  ItemDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// An item's details. Phase 6 adds the sections from the Windows app's item form.
struct ItemDetailView: View {
    let itemID: Item.ID

    @Environment(AppModel.self) private var model

    @State private var item: Item?

    var body: some View {
        Form {
            if let item {
                Section {
                    IconRow(iconName: item.iconName, title: item.name)
                        .font(.title3)
                }
                Section {
                    StatRow(title: LocalizedStringResource("Rare", table: "Dex")) {
                        RarityBadge(rarity: item.rarity)
                    }
                    StatRow("Carry Limit", value: item.carryLimit)
                    StatRow(LocalizedStringResource("SellPx", table: "Dex"), value: item.sellPrice)
                    StatRow(LocalizedStringResource("BuyPx", table: "Dex"), value: item.buyPrice)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(item.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(itemID: itemID, language: model.gameLanguage)) {
            await load()
        }
    }

    private struct TaskKey: Equatable {
        let itemID: Item.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        item = try? await Item.find(itemID, in: database, language: model.gameLanguage)
    }
}
