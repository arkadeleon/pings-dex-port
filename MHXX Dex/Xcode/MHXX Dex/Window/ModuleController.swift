//
//  ModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import Observation

/// A module's screens in one window. The window creates it on the first visit and keeps it,
/// so the list's search, filter, sort and scroll position survive switching modules.
protocol ModuleController: AnyObject {
    var listViewController: NSViewController { get }
    var detailViewController: NSViewController { get }
    /// The list's search and filter, or `nil` when the module has neither.
    var listState: ListState? { get }
    /// A control the window's toolbar shows for this module, such as the weapon class.
    var toolbarAccessory: ToolbarAccessory? { get }
    /// The filter popover's content when the module lays out its own, such as the bowgun ammo
    /// grid; `nil` shows a row per filter group.
    func makeFilterViewController() -> NSViewController?
}

extension ModuleController {
    var toolbarAccessory: ToolbarAccessory? { nil }
    func makeFilterViewController() -> NSViewController? { nil }
}

/// A module's own toolbar control, with a menu that stands in for it when the toolbar is too
/// narrow to show it.
struct ToolbarAccessory {
    let view: NSView
    let label: String
    let menu: NSMenu
}

/// A list's search text, filter groups, and row counts, driven by the window's toolbar.
@Observable
final class ListState {
    var searchText = ""
    /// The filter's groups. A module may change them, as Weapons does for each class.
    var filterGroups: [FilterGroup]
    /// The number of rows passing the current search and filter, and the total loaded rows.
    var shownCount = 0
    var totalCount = 0
    /// Extra reset work beyond the active `filterGroups`, such as Weapons' per-class filters.
    @ObservationIgnored var onReset: (() -> Void)?

    init(filterGroups: [FilterGroup] = []) {
        self.filterGroups = filterGroups
    }

    /// Whether the filter hides any rows; the toolbar's filter button is filled while it does.
    var isFiltering: Bool {
        filterGroups.contains(where: \.isActive)
    }

    /// The window subtitle summarizing the list's shown and total rows.
    var countSubtitle: String {
        guard totalCount > 0 else { return "" }
        if shownCount == totalCount {
            return totalCount.formatted()
        }
        return String(localized: "\(shownCount.formatted()) of \(totalCount.formatted())")
    }

    /// Whether `text` matches the search, ignoring case and diacritics as Finder does.
    func matchesSearch(_ text: String) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || text.localizedStandardContains(query)
    }

    /// Clears the search text and resets every filter group so a linked entry isn't hidden.
    func reset() {
        searchText = ""
        for group in filterGroups {
            group.reset()
        }
        onReset?()
    }
}

/// Creates the controller for `module` in a window.
func makeModuleController(for module: Module, navigator: Navigator) -> ModuleController {
    switch module {
    case .item: ItemModuleController(navigator: navigator)
    case .monster: MonsterModuleController(navigator: navigator)
    case .weapon: WeaponModuleController(navigator: navigator)
    case .armor: ArmorModuleController(navigator: navigator)
    case .skill: SkillModuleController(navigator: navigator)
    case .decoration: DecorationModuleController(navigator: navigator)
    case .quest: QuestModuleController(navigator: navigator)
    case .location: LocationModuleController(navigator: navigator)
    case .arenaQuest: ArenaQuestModuleController(navigator: navigator)
    case .palicoWeapon: PalicoWeaponModuleController(navigator: navigator)
    case .palicoArmor: PalicoArmorModuleController(navigator: navigator)
    case .meownsterHunters: MeownsterModuleController(navigator: navigator)
    case .kinsect: KinsectModuleController(navigator: navigator)
    case .hornMelody: HornMelodyModuleController(navigator: navigator)
    case .bowgunAmmo: BowgunAmmoModuleController(navigator: navigator)
    case .combination: CombinationModuleController(navigator: navigator)
    case .veggieElder: VeggieElderModuleController(navigator: navigator)
    case .huntersForHire: HuntersForHireModuleController(navigator: navigator)
    case .award: AwardModuleController(navigator: navigator)
    case .armorSetBuilder: ArmorSetBuilderModuleController()
    case .armorSetFinder: ArmorSetFinderModuleController()
    }
}

/// A module whose screens aren't built yet.
final class PlaceholderModuleController: ModuleController {
    let listViewController: NSViewController
    let detailViewController: NSViewController = NoSelectionViewController()
    let listState: ListState? = nil

    init(module: Module) {
        listViewController = ModulePlaceholderViewController(module: module)
    }
}

/// Shows one child view controller at a time, filling its view. The split view's list and
/// detail items hold one each, so switching modules swaps children instead of split items.
final class ContainerViewController: NSViewController {
    private(set) var child: NSViewController?

    override func loadView() {
        view = NSView()
    }

    func show(_ newChild: NSViewController) {
        guard newChild !== child else { return }
        if let child {
            child.view.removeFromSuperview()
            child.removeFromParent()
        }
        addChild(newChild)
        newChild.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(newChild.view)
        NSLayoutConstraint.activate([
            newChild.view.topAnchor.constraint(equalTo: view.topAnchor),
            newChild.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            newChild.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            newChild.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        child = newChild
    }
}
