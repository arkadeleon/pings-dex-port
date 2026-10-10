//
//  SettingsView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// Replaces the Windows app's Language and Settings menus.
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        Form {
            Section {
                Picker(selection: $model.gameLanguage) {
                    ForEach(GameLanguage.allCases) { language in
                        Text(verbatim: language.nativeName)
                            .tag(language)
                    }
                } label: {
                    Text("Language", tableName: "Dex")
                }
            } footer: {
                Text("Game data such as item and monster names uses this language. The rest of the app follows your system language.")
            }

            Section {
                Toggle(isOn: $model.hideEmptySections) {
                    Text("HideEmptyPanels", tableName: "Dex")
                }
                Toggle(isOn: $model.sortFilterListsAlphabetically) {
                    Text("SortFilterListsAlphabetically", tableName: "Dex")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(Text("Settings", tableName: "Dex"))
        #if os(macOS)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        #endif
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(AppModel())
}
