//
//  ArmorListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The armor list (the Windows app's armor form `q`), one section per set.
struct ArmorListView: View {
    @Binding var selection: Armor.ID?

    @Environment(AppModel.self) private var model

    @State private var pieces: [Armor] = []
    @State private var loadError: DatabaseError?
    @State private var searchText = ""

    // Filters, mirroring the Windows app's part, class and gender checkboxes plus rarity and slots.
    // Every option starts selected.
    @State private var parts = Set(ArmorPart.allCases)
    @State private var classes = Set(HunterClass.allCases)
    @State private var genders = Set(ArmorGender.allCases)
    @State private var rarities = Set(1...11)
    @State private var slots = Set(0...3)

    private var isFiltering: Bool {
        parts.count < ArmorPart.allCases.count || classes.count < HunterClass.allCases.count
            || genders.count < ArmorGender.allCases.count || rarities != Set(1...11) || slots != Set(0...3)
    }

    private var sets: [ArmorSet] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return ArmorSet.group(pieces.filter { piece in
            parts.contains(piece.part) && classes.contains(piece.hunterClass) && genders.contains(piece.gender)
                && rarities.contains(piece.rarity) && slots.contains(piece.slots)
                && (query.isEmpty || piece.name.localizedStandardContains(query))
        })
    }

    var body: some View {
        let sets = sets
        List(selection: $selection) {
            ForEach(sets) { set in
                Section {
                    ForEach(set.pieces) { piece in
                        ArmorRow(armor: piece)
                    }
                }
            }
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Armor", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if sets.isEmpty && !pieces.isEmpty {
                if searchText.isEmpty {
                    ContentUnavailableView("No Matching Armor", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
        .searchable(text: $searchText)
        .toolbar {
            ToolbarItem {
                Menu {
                    FilterMenu(
                        title: LocalizedStringResource("Part", table: "Dex"),
                        options: ArmorPart.allCases.map { FilterOption(id: $0, title: String(localized: $0.title)) },
                        selection: $parts
                    )
                    FilterMenu(
                        title: LocalizedStringResource("BorG", table: "Dex"),
                        options: HunterClass.allCases.map { FilterOption(id: $0, title: String(localized: $0.title)) },
                        selection: $classes
                    )
                    FilterMenu(
                        title: LocalizedStringResource("Gender", table: "Dex"),
                        options: ArmorGender.allCases.map { FilterOption(id: $0, title: String(localized: $0.title)) },
                        selection: $genders
                    )
                    FilterMenu(
                        title: LocalizedStringResource("Rare", table: "Dex"),
                        options: (1...11).map { FilterOption(id: $0, title: "\($0)") },
                        selection: $rarities
                    )
                    FilterMenu(
                        title: LocalizedStringResource("Slot", table: "Dex"),
                        options: (0...3).map { FilterOption(id: $0, title: "\($0)") },
                        selection: $slots
                    )
                    Divider()
                    Button("Reset Filters", systemImage: "arrow.counterclockwise") {
                        parts = Set(ArmorPart.allCases)
                        classes = Set(HunterClass.allCases)
                        genders = Set(ArmorGender.allCases)
                        rarities = Set(1...11)
                        slots = Set(0...3)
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
        .navigationTitle(Text(Module.armor.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            pieces = try await Armor.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}

/// Name, class, defense, slots and rarity.
private struct ArmorRow: View {
    let armor: Armor

    var body: some View {
        IconRow(iconName: armor.iconName, title: armor.name, subtitle: subtitle) {
            HStack(spacing: 8) {
                Text(armor.defense, format: .number)
                    .monospacedDigit()
                    .accessibilityLabel(Text("\(Text("Defense", tableName: "Dex")) \(armor.defense)"))
                SlotBadge(slots: armor.slots)
                RarityBadge(rarity: armor.rarity)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
    }

    private var subtitle: String? {
        var parts: [String] = []
        if armor.hunterClass != .both {
            parts.append(String(localized: armor.hunterClass.title))
        }
        if armor.gender != .both {
            parts.append(String(localized: armor.gender.title))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
