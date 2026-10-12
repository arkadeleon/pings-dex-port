//
//  LocationDetailView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// A location's area map and gathering points (the Windows app's gathering form `z`).
struct LocationDetailView: View {
    let locationID: Location.ID
    @Bindable var state: LocationListState

    @Environment(AppModel.self) private var model

    @State private var location: Location?
    @State private var items: [GatheringItem] = []
    @State private var options = GatheringFilterOptions()

    private var filteredItems: [GatheringItem] {
        items.filter { state.gatheringFilter.matches($0) }
    }

    var body: some View {
        let groups = GatheringItem.grouped(filteredItems)
        Form {
            if let location {
                Section {
                    HStack(spacing: 16) {
                        GameIcon(location.mapName, size: 128)
                        Text(location.name)
                            .font(.title2.weight(.semibold))
                    }
                }
            }

            Section {
                // A segmented picker replaces the Windows app's three side-by-side rank grids.
                Picker(selection: $state.gatheringFilter.rank) {
                    ForEach(GatheringRank.allCases) { rank in
                        Text(rank.title).tag(rank)
                    }
                } label: {
                    Text("Rank")
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                choice(LocalizedStringResource("Area", table: "Dex"), options.areas, $state.gatheringFilter.areaID)
                choice(LocalizedStringResource("TypeLabel", table: "Dex"), options.gatherTypes, $state.gatheringFilter.gatherTypeID)
            }

            if groups.isEmpty && !items.isEmpty {
                Section {
                    Text(state.gatheringFilter.isFiltering ? "No Matching Items" : "No Items at This Rank")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(groups, id: \.area) { group in
                Section {
                    ForEach(group.items) { item in
                        Button {
                            model.show(item: item.itemID)
                        } label: {
                            IconRow(iconName: item.itemIconName, title: item.itemName) {
                                GameIcon(item.gatherTypeIconName)
                                    .accessibilityHidden(false)
                                    .accessibilityLabel(Text(verbatim: gatherTypeName(item.gatherTypeID)))
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(group.area)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(location.map { Text($0.name) } ?? Text(verbatim: ""))
        .task(id: TaskKey(locationID: locationID, language: model.gameLanguage)) {
            await load()
        }
    }

    /// A single-choice picker with an "All" option, replacing one of the Windows app's combo boxes.
    private func choice(_ title: LocalizedStringResource, _ options: [FilterOption<Int>], _ selection: Binding<Int?>) -> some View {
        Picker(selection: selection) {
            Text("All").tag(Int?.none)
            ForEach(options) { option in
                if let iconName = option.iconName {
                    Label {
                        Text(option.title)
                    } icon: {
                        GameIcon(iconName)
                    }
                    .tag(Optional(option.id))
                } else {
                    Text(option.title).tag(Optional(option.id))
                }
            }
        } label: {
            Text(title)
        }
        .pickerStyle(.menu)
    }

    private func gatherTypeName(_ id: Int) -> String {
        options.gatherTypes.first { $0.id == id }?.title ?? ""
    }

    private struct TaskKey: Equatable {
        let locationID: Location.ID
        let language: GameLanguage
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        location = try? await Location.find(locationID, in: database, language: language)
        items = (try? await GatheringItem.all(at: locationID, in: database, language: language)) ?? []
        options = (try? await GatheringFilterOptions.load(in: database, language: language)) ?? GatheringFilterOptions()
    }
}
