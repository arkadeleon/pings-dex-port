//
//  PalicoArmorListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import SwiftUI

/// The Palico armor list (the Windows app's form `u`).
struct PalicoArmorListView: View {
    @Bindable var state: PalicoArmorListState
    @Binding var selection: PalicoArmor.ID?

    @Environment(AppModel.self) private var model

    @State private var pieces: [PalicoArmor] = []
    @State private var loadError: DatabaseError?

    private var isFiltering: Bool {
        state.parts.count < PalicoArmorPart.allCases.count
    }

    private var filteredPieces: [PalicoArmor] {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        return pieces.filter { piece in
            state.parts.contains(piece.part) && (query.isEmpty || piece.name.localizedStandardContains(query))
        }
    }

    var body: some View {
        let pieces = filteredPieces
        List(pieces, selection: $selection) { piece in
            IconRow(iconName: piece.iconName, title: piece.name) {
                HStack(spacing: 8) {
                    Text(piece.defense, format: .number)
                        .monospacedDigit()
                        .accessibilityLabel(Text("\(Text("Defense", tableName: "Dex")) \(piece.defense)"))
                    RarityBadge(rarity: piece.rarity)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Palico Armor", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if pieces.isEmpty && !self.pieces.isEmpty {
                if state.searchText.isEmpty {
                    ContentUnavailableView("No Matching Armor", systemImage: "line.3.horizontal.decrease.circle")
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
                        options: PalicoArmorPart.allCases.map {
                            FilterOption(id: $0, title: String(localized: $0.title), iconName: $0.iconName)
                        },
                        selection: $state.parts
                    )
                    Divider()
                    Button("Reset Filters", systemImage: "arrow.counterclockwise") {
                        state.parts = Set(PalicoArmorPart.allCases)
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
        .navigationTitle(Text(Module.palicoArmor.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            pieces = try await PalicoArmor.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
