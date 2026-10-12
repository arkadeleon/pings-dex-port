//
//  LocationListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The location list, replacing the 27 location radios of the Windows app's gathering form `z`.
struct LocationListView: View {
    @Bindable var state: LocationListState
    @Binding var selection: Location.ID?

    @Environment(AppModel.self) private var model

    @State private var locations: [Location] = []
    @State private var loadError: DatabaseError?

    private var filteredLocations: [Location] {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            return locations
        }
        return locations.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        List(filteredLocations, selection: $selection) { location in
            IconRow(iconName: location.mapName, title: location.name)
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Locations", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredLocations.isEmpty && !state.searchText.isEmpty {
                ContentUnavailableView.search(text: state.searchText)
            }
        }
        .searchable(text: $state.searchText)
        .navigationTitle(Text(Module.location.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            locations = try await Location.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
