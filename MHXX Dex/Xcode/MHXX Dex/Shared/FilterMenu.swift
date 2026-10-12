//
//  FilterMenu.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// One choice in a `FilterMenu`.
struct FilterOption<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    var iconName: String?
}

/// A multiple-choice filter, replacing the Windows app's checkbox groups.
///
/// Like the Windows app, it offers select all, select none and invert. Options are sorted by
/// title when "Sort Filter Lists Alphabetically" is on.
struct FilterMenu<ID: Hashable>: View {
    let title: LocalizedStringResource
    let options: [FilterOption<ID>]
    @Binding var selection: Set<ID>

    @Environment(AppModel.self) private var model

    private var isFiltering: Bool {
        !options.allSatisfy { selection.contains($0.id) }
    }

    private var displayedOptions: [FilterOption<ID>] {
        guard model.sortFilterListsAlphabetically else {
            return options
        }
        return options.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        Menu {
            Section {
                Button("Select All", systemImage: "checkmark.circle") {
                    selection = Set(options.map(\.id))
                }
                Button("Select None", systemImage: "circle") {
                    selection = []
                }
                Button("Invert Selection", systemImage: "arrow.left.arrow.right.circle") {
                    selection = Set(options.map(\.id)).subtracting(selection)
                }
            }
            Section {
                ForEach(displayedOptions) { option in
                    Toggle(isOn: binding(for: option.id)) {
                        if let iconName = option.iconName {
                            Label {
                                Text(option.title)
                            } icon: {
                                GameIcon(iconName)
                            }
                        } else {
                            Text(option.title)
                        }
                    }
                }
            }
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: isFiltering
                      ? "line.3.horizontal.decrease.circle.fill"
                      : "line.3.horizontal.decrease.circle")
            }
        }
        #if !os(macOS)
        // Keep the menu open while toggling several options (not available on macOS).
        .menuActionDismissBehavior(.disabled)
        #endif
    }

    private func binding(for id: ID) -> Binding<Bool> {
        Binding {
            selection.contains(id)
        } set: { isOn in
            if isOn {
                selection.insert(id)
            } else {
                selection.remove(id)
            }
        }
    }
}

#Preview {
    @Previewable @State var selection: Set<Int> = [1, 2]
    FilterMenu(
        title: LocalizedStringResource("Rare", table: "Dex"),
        options: (1...10).map { FilterOption(id: $0, title: "\($0)") },
        selection: $selection
    )
    .environment(AppModel())
    .padding()
}
