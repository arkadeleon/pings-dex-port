//
//  MainWindowController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A main window: modules in the sidebar, then the module's list and the selected entry.
/// Every window and tab has its own controller and `Navigator`.
final class MainWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate, NSSearchFieldDelegate, NSMenuItemValidation, NSToolbarItemValidation {
    let navigator: Navigator

    /// Called when the window closes, so the app delegate can release this controller.
    var onClose: (() -> Void)?

    private let splitViewController = NSSplitViewController()
    private let sidebarViewController: SidebarViewController
    private let listContainer = ContainerViewController()
    private let detailContainer = ContainerViewController()

    /// Each visited module's screens, kept so their state survives switching modules.
    private var moduleControllers: [Module: ModuleController] = [:]
    /// Search text decoded by state restoration, applied when each module is first visited.
    private var restoredSearchTexts: [Module: String] = [:]
    private var currentController: ModuleController? {
        didSet { current.listState = currentController?.listState }
    }
    /// The current module's list state, observable so the filter button follows module switches.
    private let current = CurrentList()

    private weak var searchItem: NSSearchToolbarItem?
    private weak var filterItem: NSToolbarItem?
    private weak var accessoryItem: NSToolbarItem?
    private var lastHandledLinkNavigations: [Module: Int] = [:]
    private var observationTasks: [Task<Void, Never>] = []

    init(
        destination: Destination = Destination(module: .monster),
        identifier: NSUserInterfaceItemIdentifier? = nil
    ) {
        navigator = Navigator(destination: destination)
        sidebarViewController = SidebarViewController(navigator: navigator)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        window.contentMinSize = NSSize(width: 900, height: 480)
        window.toolbarStyle = .unified
        window.isRestorable = true
        window.restorationClass = MainWindowRestoration.self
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
        let detail = NSSplitViewItem(viewController: detailContainer)
        detail.minimumThickness = 360
        for item in [sidebar, list, detail] {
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
                let module = navigator.destination.module
                return ModuleVisit(module: module, linkCount: navigator.linkNavigationCount(for: module))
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
        ]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        observationTasks.forEach { $0.cancel() }
        onClose?()
    }

    // MARK: State Restoration

    private static let restorableStateKey = "dexWindowState"

    func window(_ window: NSWindow, willEncodeRestorableState state: NSCoder) {
        var searchTexts: [String: String] = [:]
        for (module, text) in restoredSearchTexts where !text.isEmpty {
            searchTexts[module.rawValue] = text
        }
        for (module, controller) in moduleControllers {
            if let text = controller.listState?.searchText, !text.isEmpty {
                searchTexts[module.rawValue] = text
            } else {
                searchTexts.removeValue(forKey: module.rawValue)
            }
        }
        let lastEntryIDs = Dictionary(uniqueKeysWithValues: navigator.savedLastEntryIDs.map { ($0.key.rawValue, $0.value) })
        let snapshot = RestorableWindowState(
            destination: navigator.destination,
            backHistory: navigator.backHistory,
            forwardHistory: navigator.forwardHistory,
            lastEntryIDs: lastEntryIDs,
            searchTexts: searchTexts
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            state.encode(data as NSData, forKey: Self.restorableStateKey)
        }
    }

    func window(_ window: NSWindow, didDecodeRestorableState state: NSCoder) {
        guard let data = state.decodeObject(of: NSData.self, forKey: Self.restorableStateKey) as Data?,
              let snapshot = try? JSONDecoder().decode(RestorableWindowState.self, from: data) else {
            return
        }
        restoredSearchTexts = Dictionary(uniqueKeysWithValues: snapshot.searchTexts.compactMap { key, value in
            guard let module = Module(rawValue: key), !value.isEmpty else { return nil }
            return (module, value)
        })
        let lastEntryIDs: [Module: Int] = Dictionary(uniqueKeysWithValues: snapshot.lastEntryIDs.compactMap { key, value in
            guard let module = Module(rawValue: key) else { return nil }
            return (module, value)
        })
        navigator.restore(
            destination: snapshot.destination,
            backHistory: snapshot.backHistory,
            forwardHistory: snapshot.forwardHistory,
            lastEntryIDs: lastEntryIDs
        )
        show(snapshot.destination.module)
        if let savedSearch = restoredSearchTexts.removeValue(forKey: snapshot.destination.module),
           let listState = currentController?.listState {
            listState.searchText = savedSearch
            searchItem?.searchField.stringValue = savedSearch
        }
    }

    // MARK: Modules

    private func handle(_ visit: ModuleVisit) {
        show(visit.module)
        let previous = lastHandledLinkNavigations[visit.module, default: 0]
        if visit.linkCount != previous {
            lastHandledLinkNavigations[visit.module] = visit.linkCount
            currentController?.listState?.reset()
        }
    }

    private func show(_ module: Module) {
        let controller: ModuleController
        if let existing = moduleControllers[module] {
            controller = existing
        } else {
            controller = makeModuleController(for: module, navigator: navigator)
            if let savedSearch = restoredSearchTexts.removeValue(forKey: module) {
                controller.listState?.searchText = savedSearch
            }
            moduleControllers[module] = controller
        }
        currentController = controller

        listContainer.show(controller.listViewController)
        detailContainer.show(controller.detailViewController)
        window?.title = module.title
        window?.subtitle = controller.listState?.countSubtitle ?? ""

        // The search field shows this module's search, and is off where there's nothing to search.
        if let searchField = searchItem?.searchField {
            searchField.stringValue = controller.listState?.searchText ?? ""
            searchField.isEnabled = controller.listState != nil
            searchField.placeholderString = controller.listState != nil
                ? String(localized: "Search \(module.title)")
                : String(localized: "Search")
        }
        if let accessoryItem {
            showAccessory(controller.toolbarAccessory, in: accessoryItem)
        }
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
    override func newWindowForTab(_ sender: Any?) {
        guard let window else { return }
        appDelegate?.openWindow(at: navigator.destination, tabbedWith: window)
    }

    /// A row's context menu ▸ Open in New Tab.
    @objc func openInNewTab(_ sender: NSMenuItem) {
        guard let window, let box = sender.representedObject as? DestinationBox else { return }
        appDelegate?.openWindow(at: box.destination, tabbedWith: window)
    }

    /// A row's context menu ▸ Open in New Window.
    @objc func openInNewWindow(_ sender: NSMenuItem) {
        guard let box = sender.representedObject as? DestinationBox else { return }
        appDelegate?.openWindow(at: box.destination)
    }

    /// Go ▸ Back (⌘[).
    @objc func goBack(_ sender: Any?) {
        navigator.goBack()
    }

    /// Go ▸ Forward (⌘]).
    @objc func goForward(_ sender: Any?) {
        navigator.goForward()
    }

    /// Go ▸ Focus Sidebar (⌥⌘1).
    @objc func focusSidebar(_ sender: Any?) {
        if let sidebarItem = splitViewController.splitViewItems.first, sidebarItem.isCollapsed {
            splitViewController.toggleSidebar(nil)
        }
        sidebarViewController.focus()
    }

    /// Go ▸ Focus List (⌥⌘2).
    @objc func focusList(_ sender: Any?) {
        guard let target = firstFocusableListView(in: listContainer.view) else { return }
        window?.makeFirstResponder(target)
        if let tableView = target as? NSTableView, tableView.selectedRowIndexes.isEmpty, tableView.numberOfRows > 0 {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
    }

    /// Go ▸ Focus Detail (⌥⌘3).
    @objc func focusDetail(_ sender: Any?) {
        guard let target = firstFocusableDetailView(in: detailContainer.view) else { return }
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
    override func performTextFinderAction(_ sender: Any?) {
        searchItem?.beginSearchInteraction()
    }

    /// View ▸ Filter… and the toolbar's filter button.
    @objc func showFilter(_ sender: Any?) {
        guard let groups = currentController?.listState?.filterGroups, !groups.isEmpty, let filterItem else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = currentController?.makeFilterViewController() ?? FilterViewController(groups: groups)
        popover.show(relativeTo: filterItem)
    }

    /// A three-finger swipe, when the trackpad is set to swipe between pages that way.
    override func swipe(with event: NSEvent) {
        if event.deltaX > 0 {
            navigator.goBack()
        } else if event.deltaX < 0 {
            navigator.goForward()
        } else {
            super.swipe(with: event)
        }
    }

    /// The back and forward buttons of a multi-button mouse.
    override func otherMouseUp(with event: NSEvent) {
        switch event.buttonNumber {
        case 3: navigator.goBack()
        case 4: navigator.goForward()
        default: super.otherMouseUp(with: event)
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        validate(menuItem.action)
    }

    func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        validate(item.action)
    }

    private func validate(_ action: Selector?) -> Bool {
        switch action {
        case #selector(goBack(_:)): navigator.canGoBack
        case #selector(goForward(_:)): navigator.canGoForward
        case #selector(performTextFinderAction(_:)): currentController?.listState != nil && searchItem != nil
        case #selector(showFilter(_:)): !(currentController?.listState?.filterGroups.isEmpty ?? true) && filterItem != nil
        default: true
        }
    }

    private var appDelegate: AppDelegate? {
        NSApp.delegate as? AppDelegate
    }

    // MARK: Search

    func controlTextDidChange(_ notification: Notification) {
        guard let searchField = notification.object as? NSSearchField else { return }
        currentController?.listState?.searchText = searchField.stringValue
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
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

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, Self.backItem, Self.forwardItem, .flexibleSpace, Self.accessoryItemIdentifier, Self.filterItemIdentifier, Self.searchItemIdentifier]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, Self.backItem, Self.forwardItem, Self.accessoryItemIdentifier, Self.filterItemIdentifier, Self.searchItemIdentifier, .space, .flexibleSpace]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case Self.backItem:
            return button(itemIdentifier, label: String(localized: "Back"), symbol: "chevron.backward", action: #selector(goBack(_:)), isNavigational: true)
        case Self.forwardItem:
            return button(itemIdentifier, label: String(localized: "Forward"), symbol: "chevron.forward", action: #selector(goForward(_:)), isNavigational: true)
        case Self.filterItemIdentifier:
            let item = button(itemIdentifier, label: String(localized: "Filter", table: "Dex"), symbol: "line.3.horizontal.decrease", action: #selector(showFilter(_:)), isNavigational: false)
            if flag {
                filterItem = item
            }
            return item
        case Self.accessoryItemIdentifier:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.paletteLabel = String(localized: "Module Options")
            showAccessory(flag ? currentController?.toolbarAccessory : nil, in: item)
            if flag {
                accessoryItem = item
            }
            return item
        case Self.searchItemIdentifier:
            let item = NSSearchToolbarItem(itemIdentifier: itemIdentifier)
            item.searchField.delegate = self
            item.searchField.isEnabled = currentController?.listState != nil
            item.searchField.stringValue = currentController?.listState?.searchText ?? ""
            item.searchField.placeholderString = currentController?.listState != nil
                ? String(localized: "Search \(navigator.destination.module.title)")
                : String(localized: "Search")
            if flag {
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
private nonisolated struct ModuleVisit: Equatable, Sendable {
    let module: Module
    let linkCount: Int
}

/// Encoded into each main window's restorable state so windows and tabs reopen with their
/// module, selection, history, and search queries intact.
private nonisolated struct RestorableWindowState: Codable, Sendable {
    let destination: Destination
    let backHistory: [Destination]
    let forwardHistory: [Destination]
    let lastEntryIDs: [String: Int]
    let searchTexts: [String: String]
}

/// Recreates main windows (and their tab groups) during macOS window state restoration.
@objc final class MainWindowRestoration: NSObject, NSWindowRestoration {
    static func restoreWindow(
        withIdentifier identifier: NSUserInterfaceItemIdentifier,
        state: NSCoder,
        completionHandler: @escaping (NSWindow?, (any Error)?) -> Void
    ) {
        guard let appDelegate = NSApp.delegate as? AppDelegate else {
            completionHandler(nil, nil)
            return
        }
        let controller = appDelegate.restoreMainWindow(withIdentifier: identifier)
        completionHandler(controller.window, nil)
    }
}
