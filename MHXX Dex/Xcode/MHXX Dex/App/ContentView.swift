//
//  ContentView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        NavigationSplitView {
            ModuleSidebar(selection: $model.selectedModule)
        } detail: {
            if let error = model.databaseError {
                DatabaseErrorView(error: error)
            } else if let module = model.selectedModule {
                ModuleView(module: module)
            } else {
                ContentUnavailableView("Select a Section", systemImage: "sidebar.left")
            }
        }
    }
}

/// The 21 modules, grouped like the rows of the Windows app's main window.
private struct ModuleSidebar: View {
    @Binding var selection: Module?

    #if !os(macOS)
    @State private var isShowingSettings = false
    #endif

    var body: some View {
        List(selection: $selection) {
            ForEach(Module.groups, id: \.self) { group in
                Section {
                    ForEach(group) { module in
                        Label {
                            Text(module.title)
                        } icon: {
                            GameIcon(module.iconName)
                        }
                        .tag(module)
                    }
                }
            }
        }
        .navigationTitle("MHXX Dex")
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        #if !os(macOS)
        .toolbar {
            ToolbarItem {
                Button {
                    isShowingSettings = true
                } label: {
                    Label {
                        Text("Settings", tableName: "Dex")
                    } icon: {
                        Image(systemName: "gearshape")
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            NavigationStack {
                SettingsView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") {
                                isShowingSettings = false
                            }
                        }
                    }
            }
        }
        #endif
    }
}

/// The screen for one module. Modules are filled in by later phases.
private struct ModuleView: View {
    let module: Module

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(module.title)
            } icon: {
                GameIcon(module.iconName, size: 48)
            }
        } description: {
            Text("This section isn't available yet.")
        }
        .navigationTitle(Text(module.title))
    }
}

private struct DatabaseErrorView: View {
    let error: DatabaseError

    var body: some View {
        ContentUnavailableView {
            Label("Can't Open the Game Database", systemImage: "exclamationmark.triangle")
        } description: {
            Text(verbatim: String(describing: error))
        }
    }
}

#Preview {
    ContentView()
        .environment(AppModel())
}
