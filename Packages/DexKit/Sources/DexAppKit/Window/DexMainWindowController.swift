//
//  DexMainWindowController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import Observation

/// A main window: modules in the sidebar, then the module's list and detail panes (or a single
/// full-width pane for calculators and builders). Every window and tab has its own controller
/// and `DexNavigator`.
public final class DexMainWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate, NSSearchFieldDelegate, NSMenuItemValidation, NSToolbarItemValidation {
    public let context: DexWindowContext
    public var navigator: DexNavigator { context.navigator }

    /// Called when the window closes, so the app delegate can release this controller.
    public var onClose: (() -> Void)?

    private let configuration: any DexAppConfiguration
    private let splitViewController = NSSplitViewController()
    private let sidebarViewController: DexSidebarViewController
    private let listContainer = ContainerViewController()
    private let detailContainer = ContainerViewController()
    private let detailSplitItem: NSSplitViewItem

    /// Each visited module's screens, kept so their state survives switching modules.
    private var moduleControllers: [DexModuleID : any DexModuleController] = [:]
    /// Search text decoded by state restoration, applied when each module is first visited.
    private var restoredSearchTexts: [DexModuleID : String] = [:]
    /// Module-specific state decoded by state restoration, applied when each module is first visited.
    private var restoredModuleStates: [DexModuleID : Data] = [:]
    /// Optional toolbar control shared across multiple modules in this window.
    private let windowToolbarAccessory: WindowToolbarAccessory?
    private var currentController: (any DexModuleController)? {
        didSet { current.listState = currentController?.listState }
    }
    /// The current module's list state, observable so the filter button follows module switches.
    private let current = CurrentList()

    private weak var searchItem: NSSearchToolbarItem?
    private weak var filterItem: NSToolbarItem?
    private weak var accessoryItem: NSToolbarItem?
    private var lastHandledLinkNavigations: [DexModuleID : Int] = [:]
    private var observationTasks: [Task<Void, Never>] = []

    public init(
        configuration: any DexAppConfiguration,
        destination: DexDestination,
        database: Result<Database, DatabaseError>,
        settings: DexSettings? = nil,
        identifier: NSUserInterfaceItemIdentifier? = nil
    ) {
        self.configuration = configuration
        let navigator = DexNavigator(destination: destination)
        let context = DexWindowContext(navigator: navigator, database: database, settings: settings ?? .shared)
        self.context = context
        sidebarViewController = DexSidebarViewController(sections: configuration.sidebarSections, navigator: navigator)
        detailSplitItem = NSSplitViewItem(viewController: detailContainer)
        windowToolbarAccessory = configuration.makeWindowToolbarAccessory(context: context)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        window.contentMinSize = NSSize(width: 900, height: 480)
        window.toolbarStyle = .unified
        window.isRestorable = true
        window.restorationClass = DexMainWindowRestoration.self
        window.identifier = identifier ?? NSUserInterfaceItemIdentifier("MainWindow-\(UUID().uuidString)")
        window.autorecalculatesKeyViewLoop = true
        super.init(window: window)

        sidebarViewController.onFocusList = { [weak self] in
            self?.focusList(nil)
        }
        let sidebar = NSSplitViewItem(sidebarWithViewController: sidebarViewController)
        sidebar.minimumThickness = 180
        sidebar.maximumThickness = 280
        let list = NSSplitViewItem(contentListWithViewController: listContainer)
        list.minimumThickness = 300
        detailSplitItem.minimumThickness = 360
        detailSplitItem.canCollapse = true
        for item in [sidebar, list, detailSplitItem] {
            splitViewController.addSplitViewItem(item)
        }
        // Without a saved layout, start with the list wide enough for its columns.
        let isFirstLayout = UserDefaults.standard.object(forKey: "NSSplitView Subview Frames MainSplitView") == nil
        splitViewController.splitView.autosaveName = "MainSplitView"

        window.contentViewController = splitViewController
        window.setContentSize(NSSize(width: 1100, height: 700))
        if isFirstLayout {
            splitViewController.splitView.setPosition(200, ofDividerAt: 0)
            splitViewController.splitView.setPosition(660, ofDividerAt: 1)
        }
        window.center()
        window.delegate = self
        window.setFrameAutosaveName("MainWindow")

        let toolbar = NSToolbar(identifier: "MainWindow")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = true
        toolbar.autosavesConfiguration = true
        window.toolbar = toolbar

        observationTasks = [
            observeChanges({ [navigator] in
                let moduleID = navigator.destination.moduleID
                return ModuleVisit(moduleID: moduleID, linkCount: navigator.linkNavigationCount(for: moduleID))
            }) { [weak self] visit in
                self?.handle(visit)
            },
            observeChanges({ [navigator] in navigator.destination }) { [weak self] _ in
                self?.window?.invalidateRestorableState()
            },
            observeChanges({ [current] in current.listState?.searchText ?? "" }) { [weak self] searchText in
                if let searchField = self?.searchItem?.searchField, searchField.stringValue != searchText {
                    searchField.stringValue = searchText
                }
                self?.window?.invalidateRestorableState()
            },
            observeChanges({ [current] in current.listState?.countSubtitle ?? "" }) { [weak self] subtitle in
                self?.window?.subtitle = subtitle
            },
            observeChanges({ [current] in current.listState?.isFiltering ?? false }) { [weak self] isFiltering in
                // An active filter tints the same symbol with the accent color.
                let image = NSImage(systemSymbolName: "line.3.horizontal.decrease", accessibilityDescription: nil)
                self?.filterItem?.image = isFiltering
                    ? image?.withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.controlAccentColor]))
                    : image
            },
            observeChanges({ [current] in current.listState?.hasFilters ?? false }) { [weak self] hasFilters in
                self?.filterItem?.isHidden = !hasFilters
            },
        ]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func windowWillClose(_ notification: Notification) {
        observationTasks.forEach { $0.cancel() }
        onClose?()
    }

    // MARK: State Restoration

    private static let restorableStateKey = "dexWindowState"

    public func window(_ window: NSWindow, willEncodeRestorableState state: NSCoder) {
        var searchTexts: [String : String] = [:]
        for (moduleID, text) in restoredSearchTexts where !text.isEmpty {
            searchTexts[moduleID.rawValue] = text
        }
        for (moduleID, controller) in moduleControllers {
            if let text = controller.listState?.searchText, !text.isEmpty {
                searchTexts[moduleID.rawValue] = text
            } else {
                searchTexts.removeValue(forKey: moduleID.rawValue)
            }
        }
        var moduleStates: [String : Data] = [:]
        for (moduleID, data) in restoredModuleStates {
            moduleStates[moduleID.rawValue] = data
        }
        for (moduleID, controller) in moduleControllers {
            if let data = controller.encodeRestorableState() {
                moduleStates[moduleID.rawValue] = data
            } else {
                moduleStates.removeValue(forKey: moduleID.rawValue)
            }
        }
        let lastEntryIDs = Dictionary(uniqueKeysWithValues: navigator.savedLastEntryIDs.map { ($0.key.rawValue, $0.value) })
        let snapshot = RestorableWindowState(
            destination: navigator.destination,
            backHistory: navigator.backHistory,
            forwardHistory: navigator.forwardHistory,
            lastEntryIDs: lastEntryIDs,
            searchTexts: searchTexts,
            moduleStates: moduleStates
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            state.encode(data as NSData, forKey: Self.restorableStateKey)
        }
    }

    public func window(_ window: NSWindow, didDecodeRestorableState state: NSCoder) {
        guard let data = state.decodeObject(of: NSData.self, forKey: Self.restorableStateKey) as Data?,
              let snapshot = try? JSONDecoder().decode(RestorableWindowState.self, from: data) else {
            return
        }
        restoredSearchTexts = Dictionary(uniqueKeysWithValues: snapshot.searchTexts.compactMap { key, value in
            guard !value.isEmpty else { return nil }
            return (DexModuleID(rawValue: key), value)
        })
        restoredModuleStates = Dictionary(uniqueKeysWithValues: snapshot.moduleStates.map { key, value in
            (DexModuleID(rawValue: key), value)
        })
        let lastEntryIDs: [DexModuleID : Int] = Dictionary(uniqueKeysWithValues: snapshot.lastEntryIDs.map { key, value in
            (DexModuleID(rawValue: key), value)
        })
        navigator.restore(
            destination: snapshot.destination,
            backHistory: snapshot.backHistory,
            forwardHistory: snapshot.forwardHistory,
            lastEntryIDs: lastEntryIDs
        )
        show(snapshot.destination.moduleID)
        if let savedSearch = restoredSearchTexts.removeValue(forKey: snapshot.destination.moduleID),
           let listState = currentController?.listState {
            listState.searchText = savedSearch
            searchItem?.searchField.stringValue = savedSearch
        }
        if let savedState = restoredModuleStates.removeValue(forKey: snapshot.destination.moduleID) {
            currentController?.restoreState(from: savedState)
        }
    }

    // MARK: Modules

    private func handle(_ visit: ModuleVisit) {
        show(visit.moduleID)
        let previous = lastHandledLinkNavigations[visit.moduleID, default: 0]
        if visit.linkCount != previous {
            lastHandledLinkNavigations[visit.moduleID] = visit.linkCount
            currentController?.listState?.reset()
        }
    }

    private func show(_ moduleID: DexModuleID) {
        let controller: any DexModuleController
        if let existing = moduleControllers[moduleID] {
            controller = existing
        } else {
            controller = configuration.makeModuleController(for: moduleID, context: context)
            if let savedSearch = restoredSearchTexts.removeValue(forKey: moduleID) {
                controller.listState?.searchText = savedSearch
            }
            if let savedState = restoredModuleStates.removeValue(forKey: moduleID) {
                controller.restoreState(from: savedState)
            }
            moduleControllers[moduleID] = controller
        }
        currentController = controller

        switch controller.layout {
        case .masterDetail(let list, let detail):
            detailSplitItem.isCollapsed = false
            listContainer.show(list, respectsSafeArea: false)
            detailContainer.show(detail, respectsSafeArea: false)
        case .singlePane(let content, let extendsUnderTitlebar):
            listContainer.show(content, respectsSafeArea: !extendsUnderTitlebar)
            detailSplitItem.isCollapsed = true
        }

        let moduleTitle = configuration.descriptor(for: moduleID)?.title ?? moduleID.rawValue
        window?.title = moduleTitle
        window?.subtitle = controller.listState?.countSubtitle ?? ""

        // The search and filter items appear only for modules that support them.
        let hasSearch = controller.listState != nil
        if let searchItem {
            searchItem.isHidden = !hasSearch
            let searchField = searchItem.searchField
            searchField.stringValue = controller.listState?.searchText ?? ""
            searchField.isEnabled = hasSearch
            searchField.placeholderString = hasSearch
                ? String(localized: "Search \(moduleTitle)", bundle: .module)
                : String(localized: "Search", bundle: .module)
        }
        filterItem?.isHidden = !(controller.listState?.hasFilters ?? false)
        if let accessoryItem {
            showAccessory(activeToolbarAccessory(for: moduleID, controller: controller), in: accessoryItem)
        }
    }

    private func activeToolbarAccessory(
        for moduleID: DexModuleID,
        controller: (any DexModuleController)?
    ) -> ToolbarAccessory? {
        if let moduleAccessory = controller?.toolbarAccessory {
            return moduleAccessory
        }
        if let shared = windowToolbarAccessory, shared.isVisible(moduleID) {
            return shared.accessory
        }
        return nil
    }

    /// Puts the module's own control in the toolbar, or hides the item when it has none.
    private func showAccessory(_ accessory: ToolbarAccessory?, in item: NSToolbarItem) {
        item.view = accessory?.view
        item.label = accessory?.label ?? ""
        item.toolTip = accessory?.label
        let menuItem = NSMenuItem(title: accessory?.label ?? "", action: nil, keyEquivalent: "")
        menuItem.submenu = accessory?.menu
        item.menuFormRepresentation = menuItem
        item.isHidden = accessory == nil
    }

    // MARK: Actions

    /// File ▸ New Tab and the tab bar's + button. The tab opens where this window is, as in Finder.
    public override func newWindowForTab(_ sender: Any?) {
        guard let window else { return }
        appDelegate?.openWindow(at: navigator.destination, tabbedWith: window)
    }

    /// A row's context menu ▸ Open in New Tab.
    @objc public func openInNewTab(_ sender: NSMenuItem) {
        guard let window, let box = sender.representedObject as? DestinationBox else { return }
        appDelegate?.openWindow(at: box.destination, tabbedWith: window)
    }

    /// A row's context menu ▸ Open in New Window.
    @objc public func openInNewWindow(_ sender: NSMenuItem) {
        guard let box = sender.representedObject as? DestinationBox else { return }
        appDelegate?.openWindow(at: box.destination)
    }

    /// Go ▸ Back (⌘[).
    @objc public func goBack(_ sender: Any?) {
        navigator.goBack()
    }

    /// Go ▸ Forward (⌘]).
    @objc public func goForward(_ sender: Any?) {
        navigator.goForward()
    }

    /// Go ▸ Focus Sidebar (⌥⌘1).
    @objc public func focusSidebar(_ sender: Any?) {
        if let sidebarItem = splitViewController.splitViewItems.first, sidebarItem.isCollapsed {
            splitViewController.toggleSidebar(nil)
        }
        sidebarViewController.focus()
    }

    /// Go ▸ Focus List (⌥⌘2).
    @objc public func focusList(_ sender: Any?) {
        guard let target = firstFocusableListView(in: listContainer.view) else { return }
        window?.makeFirstResponder(target)
        if let tableView = target as? NSTableView, tableView.selectedRowIndexes.isEmpty, tableView.numberOfRows > 0 {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
    }

    /// Go ▸ Focus Detail (⌥⌘3).
    @objc public func focusDetail(_ sender: Any?) {
        guard !detailSplitItem.isCollapsed, let target = firstFocusableDetailView(in: detailContainer.view) else { return }
        window?.makeFirstResponder(target)
    }

    private func firstFocusableListView(in root: NSView) -> NSView? {
        if let table = firstVisibleView(ofType: NSTableView.self, in: root) {
            return table
        }
        return firstVisibleView(ofType: NSControl.self, in: root) { $0.isEnabled && $0.acceptsFirstResponder }
    }

    private func firstFocusableDetailView(in root: NSView) -> NSView? {
        if let stack = firstVisibleView(ofType: DetailStackView.self, in: root) {
            return stack
        }
        if let table = firstVisibleView(ofType: NSTableView.self, in: root) {
            return table
        }
        return firstVisibleView(ofType: NSControl.self, in: root) { $0.isEnabled && $0.acceptsFirstResponder }
    }

    private func firstVisibleView<T: NSView>(ofType type: T.Type, in root: NSView, matching predicate: (T) -> Bool = { _ in true }) -> T? {
        guard !root.isHidden else { return nil }
        if let match = root as? T, predicate(match) {
            return match
        }
        for subview in root.subviews {
            if let found = firstVisibleView(ofType: type, in: subview, matching: predicate) {
                return found
            }
        }
        return nil
    }

    /// Edit ▸ Find ▸ Find… (⌘F) moves to the toolbar's search field.
    public override func performTextFinderAction(_ sender: Any?) {
        searchItem?.beginSearchInteraction()
    }

    /// View ▸ Filter… and the toolbar's filter button.
    @objc public func showFilter(_ sender: Any?) {
        guard let state = currentController?.listState, state.hasFilters, let filterItem else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = currentController?.makeFilterViewController()
            ?? FilterViewController(groups: state.filterGroups, rangeFilters: state.rangeFilters, settings: context.settings)
        popover.show(relativeTo: filterItem)
    }

    /// A three-finger swipe, when the trackpad is set to swipe between pages that way.
    public override func swipe(with event: NSEvent) {
        if event.deltaX > 0 {
            navigator.goBack()
        } else if event.deltaX < 0 {
            navigator.goForward()
        } else {
            super.swipe(with: event)
        }
    }

    /// The back and forward buttons of a multi-button mouse.
    public override func otherMouseUp(with event: NSEvent) {
        switch event.buttonNumber {
        case 3: navigator.goBack()
        case 4: navigator.goForward()
        default: super.otherMouseUp(with: event)
        }
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        validate(menuItem.action)
    }

    public func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        validate(item.action)
    }

    private func validate(_ action: Selector?) -> Bool {
        switch action {
        case #selector(goBack(_:)): navigator.canGoBack
        case #selector(goForward(_:)): navigator.canGoForward
        case #selector(focusDetail(_:)): !detailSplitItem.isCollapsed
        case #selector(performTextFinderAction(_:)): currentController?.listState != nil && searchItem != nil
        case #selector(showFilter(_:)): (currentController?.listState?.hasFilters ?? false) && filterItem != nil
        default: true
        }
    }

    private var appDelegate: DexAppDelegate? {
        NSApp.delegate as? DexAppDelegate
    }

    // MARK: Search

    public func controlTextDidChange(_ notification: Notification) {
        guard let searchField = notification.object as? NSSearchField else { return }
        currentController?.listState?.searchText = searchField.stringValue
    }

    public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard control === searchItem?.searchField else { return false }
        if commandSelector == #selector(NSResponder.moveDown(_:)) || commandSelector == #selector(NSResponder.insertNewline(_:)) {
            focusList(nil)
            return true
        }
        return false
    }

    // MARK: NSToolbarDelegate

    private static let backItem = NSToolbarItem.Identifier("Back")
    private static let forwardItem = NSToolbarItem.Identifier("Forward")
    private static let filterItemIdentifier = NSToolbarItem.Identifier("Filter")
    private static let accessoryItemIdentifier = NSToolbarItem.Identifier("ModuleAccessory")
    private static let searchItemIdentifier = NSToolbarItem.Identifier("Search")

    public func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, Self.backItem, Self.forwardItem, .flexibleSpace, Self.accessoryItemIdentifier, Self.filterItemIdentifier, Self.searchItemIdentifier]
    }

    public func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, Self.backItem, Self.forwardItem, Self.accessoryItemIdentifier, Self.filterItemIdentifier, Self.searchItemIdentifier, .space, .flexibleSpace]
    }

    public func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case Self.backItem:
            return button(itemIdentifier, label: String(localized: "Back", bundle: .module), symbol: "chevron.backward", action: #selector(goBack(_:)), isNavigational: true)
        case Self.forwardItem:
            return button(itemIdentifier, label: String(localized: "Forward", bundle: .module), symbol: "chevron.forward", action: #selector(goForward(_:)), isNavigational: true)
        case Self.filterItemIdentifier:
            let item = button(itemIdentifier, label: String(localized: "Filter", bundle: .module), symbol: "line.3.horizontal.decrease", action: #selector(showFilter(_:)), isNavigational: false)
            if flag {
                item.isHidden = !(currentController?.listState?.hasFilters ?? false)
                filterItem = item
            }
            return item
        case Self.accessoryItemIdentifier:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.paletteLabel = String(localized: "Module Options", bundle: .module)
            let accessory = flag ? activeToolbarAccessory(for: navigator.destination.moduleID, controller: currentController) : nil
            showAccessory(accessory, in: item)
            if flag {
                accessoryItem = item
            }
            return item
        case Self.searchItemIdentifier:
            let item = NSSearchToolbarItem(itemIdentifier: itemIdentifier)
            let hasSearch = currentController?.listState != nil
            item.searchField.delegate = self
            item.searchField.isEnabled = hasSearch
            item.searchField.stringValue = currentController?.listState?.searchText ?? ""
            let moduleTitle = configuration.descriptor(for: navigator.destination.moduleID)?.title ?? navigator.destination.moduleID.rawValue
            item.searchField.placeholderString = hasSearch
                ? String(localized: "Search \(moduleTitle)", bundle: .module)
                : String(localized: "Search", bundle: .module)
            if flag {
                item.isHidden = !hasSearch
                searchItem = item
            }
            return item
        default:
            return nil
        }
    }

    private func button(_ identifier: NSToolbarItem.Identifier, label: String, symbol: String, action: Selector, isNavigational: Bool) -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = label
        item.toolTip = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        item.isNavigational = isNavigational
        item.action = action
        return item
    }
}

/// The window's current list state, observable so views can follow module switches.
@Observable
private final class CurrentList {
    var listState: ListState?
}

/// Pairs the shown module with its cross-link counter so link jumps reset filters even within
/// the same module.
private struct ModuleVisit: Equatable, Sendable {
    let moduleID: DexModuleID
    let linkCount: Int
}

/// Encoded into each main window's restorable state so windows and tabs reopen with their
/// module, selection, history, search queries, and per-module state intact.
private struct RestorableWindowState: Codable, Sendable {
    let destination: DexDestination
    let backHistory: [DexDestination]
    let forwardHistory: [DexDestination]
    let lastEntryIDs: [String : Int]
    let searchTexts: [String : String]
    let moduleStates: [String : Data]

    init(
        destination: DexDestination,
        backHistory: [DexDestination],
        forwardHistory: [DexDestination],
        lastEntryIDs: [String : Int],
        searchTexts: [String : String],
        moduleStates: [String : Data]
    ) {
        self.destination = destination
        self.backHistory = backHistory
        self.forwardHistory = forwardHistory
        self.lastEntryIDs = lastEntryIDs
        self.searchTexts = searchTexts
        self.moduleStates = moduleStates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        destination = try container.decode(DexDestination.self, forKey: .destination)
        backHistory = try container.decode([DexDestination].self, forKey: .backHistory)
        forwardHistory = try container.decode([DexDestination].self, forKey: .forwardHistory)
        lastEntryIDs = try container.decode([String : Int].self, forKey: .lastEntryIDs)
        searchTexts = try container.decode([String : String].self, forKey: .searchTexts)
        moduleStates = try container.decodeIfPresent([String : Data].self, forKey: .moduleStates) ?? [:]
    }
}

/// Recreates main windows (and their tab groups) during macOS window state restoration.
@objc public final class DexMainWindowRestoration: NSObject, NSWindowRestoration {
    public static func restoreWindow(
        withIdentifier identifier: NSUserInterfaceItemIdentifier,
        state: NSCoder,
        completionHandler: @escaping (NSWindow?, (any Error)?) -> Void
    ) {
        guard let appDelegate = NSApp.delegate as? DexAppDelegate else {
            completionHandler(nil, nil)
            return
        }
        let controller = appDelegate.restoreMainWindow(withIdentifier: identifier)
        completionHandler(controller.window, nil)
    }
}
