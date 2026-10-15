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
        } content: {
            if let error = model.databaseError {
                DatabaseErrorView(error: error)
            } else if let module = model.selectedModule {
                ModuleListView(module: module)
            } else {
                ContentUnavailableView("Select a Section", systemImage: "sidebar.left")
            }
        } detail: {
            detail
                .toolbar {
                    ToolbarItemGroup(placement: .navigation) {
                        HistoryButtons()
                    }
                }
        }
        .onAppear {
            model.recordHistoryEntry()
        }
        .onChange(of: model.historyEntry) {
            model.recordHistoryEntry()
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch model.selectedModule {
        case .monster:
            if let monsterID = model.selectedMonsterID {
                MonsterDetailView(monsterID: monsterID)
                    .id(monsterID)
            }
        case .location:
            if let locationID = model.selectedLocationID {
                LocationDetailView(locationID: locationID, state: model.locationList)
                    .id(locationID)
            }
        case .weapon:
            if let weaponID = model.selectedWeaponID {
                WeaponDetailView(weaponID: weaponID)
                    .id(weaponID)
            }
        case .armor:
            if let armorID = model.selectedArmorID {
                ArmorDetailView(armorID: armorID)
                    .id(armorID)
            }
        case .skill:
            if let treeID = model.selectedSkillTreeID {
                SkillTreeDetailView(treeID: treeID)
                    .id(treeID)
            }
        case .decoration:
            if let jewelID = model.selectedJewelID {
                JewelDetailView(jewelID: jewelID)
                    .id(jewelID)
            }
        case .quest:
            if let questID = model.selectedQuestID {
                QuestDetailView(questID: questID)
                    .id(questID)
            }
        case .arenaQuest:
            if let questID = model.selectedArenaQuestID {
                ArenaQuestDetailView(questID: questID, state: model.arenaQuestList)
                    .id(questID)
            }
        case .palicoWeapon:
            if let weaponID = model.selectedPalicoWeaponID {
                PalicoWeaponDetailView(weaponID: weaponID)
                    .id(weaponID)
            }
        case .palicoArmor:
            if let armorID = model.selectedPalicoArmorID {
                PalicoArmorDetailView(armorID: armorID)
                    .id(armorID)
            }
        case .item:
            if let itemID = model.selectedItemID {
                ItemDetailView(itemID: itemID)
                    .id(itemID)
            }
        default:
            EmptyView()
        }
    }
}

/// Finder-style back and forward buttons that step through the app's navigation history.
///
/// They're hidden when the split view collapses into a stack (iPhone, or a narrow iPad window),
/// which has its own back button.
private struct HistoryButtons: View {
    @Environment(AppModel.self) private var model

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        #if os(iOS)
        if horizontalSizeClass != .compact {
            buttons
        }
        #else
        buttons
        #endif
    }

    @ViewBuilder
    private var buttons: some View {
        Button {
            model.goBack()
        } label: {
            Label("Back", systemImage: "chevron.backward")
        }
        .keyboardShortcut("[", modifiers: .command)
        .disabled(!model.canGoBack)

        Button {
            model.goForward()
        } label: {
            Label("Forward", systemImage: "chevron.forward")
        }
        .keyboardShortcut("]", modifiers: .command)
        .disabled(!model.canGoForward)
    }
}

/// The middle column: the list for the selected module.
private struct ModuleListView: View {
    let module: Module

    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        switch module {
        case .monster:
            MonsterListView(state: model.monsterList, selection: $model.selectedMonsterID)
        case .location:
            LocationListView(state: model.locationList, selection: $model.selectedLocationID)
        case .weapon:
            WeaponListView(state: model.weaponList, selection: $model.selectedWeaponID)
        case .armor:
            ArmorListView(state: model.armorList, selection: $model.selectedArmorID)
        case .skill:
            SkillTreeListView(state: model.skillTreeList, selection: $model.selectedSkillTreeID)
        case .decoration:
            JewelListView(state: model.jewelList, selection: $model.selectedJewelID)
        case .quest:
            QuestListView(state: model.questList, selection: $model.selectedQuestID)
        case .arenaQuest:
            ArenaQuestListView(state: model.arenaQuestList, selection: $model.selectedArenaQuestID)
        case .palicoWeapon:
            PalicoWeaponListView(state: model.palicoWeaponList, selection: $model.selectedPalicoWeaponID)
        case .palicoArmor:
            PalicoArmorListView(state: model.palicoArmorList, selection: $model.selectedPalicoArmorID)
        case .item:
            ItemListView(state: model.itemList, selection: $model.selectedItemID)
        default:
            ModulePlaceholderView(module: module)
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

/// Shown for modules that later phases fill in.
private struct ModulePlaceholderView: View {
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
