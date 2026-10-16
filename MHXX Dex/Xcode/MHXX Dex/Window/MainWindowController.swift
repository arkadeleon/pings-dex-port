//
//  MainWindowController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A main window: modules in the sidebar, then the module's list and the selected entry.
/// Every window and tab has its own controller and `Navigator`.
final class MainWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate, NSMenuItemValidation, NSToolbarItemValidation {
    let navigator: Navigator

    /// Called when the window closes, so the app delegate can release this controller.
    var onClose: (() -> Void)?

    private let splitViewController = NSSplitViewController()
    private var titleTask: Task<Void, Never>?

    init(destination: Destination = Destination(module: .monster)) {
        navigator = Navigator(destination: destination)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        window.contentMinSize = NSSize(width: 900, height: 480)
        window.toolbarStyle = .unified
        super.init(window: window)

        let sidebar = NSSplitViewItem(sidebarWithViewController: SidebarViewController(navigator: navigator))
        sidebar.minimumThickness = 180
        sidebar.maximumThickness = 280
        let list = NSSplitViewItem(contentListWithViewController: ModulePlaceholderViewController(navigator: navigator))
        list.minimumThickness = 260
        let detail = NSSplitViewItem(viewController: NoSelectionViewController())
        detail.minimumThickness = 360
        for item in [sidebar, list, detail] {
            splitViewController.addSplitViewItem(item)
        }
        splitViewController.splitView.autosaveName = "MainSplitView"

        window.contentViewController = splitViewController
        window.setContentSize(NSSize(width: 1100, height: 700))
        window.center()
        window.delegate = self
        window.setFrameAutosaveName("MainWindow")

        let toolbar = NSToolbar(identifier: "MainWindow")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = true
        toolbar.autosavesConfiguration = true
        window.toolbar = toolbar

        titleTask = observeChanges({ [navigator] in navigator.destination.module }) { [weak window] module in
            window?.title = module.title
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func windowWillClose(_ notification: Notification) {
        titleTask?.cancel()
        onClose?()
    }

    // MARK: Actions

    /// File ▸ New Tab and the tab bar's + button. The tab opens where this window is, as in Finder.
    override func newWindowForTab(_ sender: Any?) {
        guard let window, let delegate = NSApp.delegate as? AppDelegate else { return }
        delegate.openWindow(at: Destination(module: navigator.destination.module, entryID: navigator.destination.entryID), tabbedWith: window)
    }

    /// Go ▸ Back (⌘[).
    @objc func goBack(_ sender: Any?) {
        navigator.goBack()
    }

    /// Go ▸ Forward (⌘]).
    @objc func goForward(_ sender: Any?) {
        navigator.goForward()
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
        default: true
        }
    }

    // MARK: NSToolbarDelegate

    private static let backItem = NSToolbarItem.Identifier("Back")
    private static let forwardItem = NSToolbarItem.Identifier("Forward")
    private static let filterItem = NSToolbarItem.Identifier("Filter")
    private static let searchItem = NSToolbarItem.Identifier("Search")

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, Self.backItem, Self.forwardItem, .flexibleSpace, Self.filterItem, Self.searchItem]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, Self.backItem, Self.forwardItem, Self.filterItem, Self.searchItem, .space, .flexibleSpace]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case Self.backItem:
            return navigationItem(itemIdentifier, label: String(localized: "Back"), symbol: "chevron.backward", action: #selector(goBack(_:)))
        case Self.forwardItem:
            return navigationItem(itemIdentifier, label: String(localized: "Forward"), symbol: "chevron.forward", action: #selector(goForward(_:)))
        case Self.filterItem:
            // Enabled by modules with filters, from Phase 4.
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = String(localized: "Filter")
            item.image = NSImage(systemSymbolName: "line.3.horizontal.decrease", accessibilityDescription: nil)
            item.autovalidates = false
            item.isEnabled = false
            return item
        case Self.searchItem:
            // Enabled by modules with lists, from Phase 4.
            let item = NSSearchToolbarItem(itemIdentifier: itemIdentifier)
            item.searchField.isEnabled = false
            return item
        default:
            return nil
        }
    }

    private func navigationItem(_ identifier: NSToolbarItem.Identifier, label: String, symbol: String, action: Selector) -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = label
        item.toolTip = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        item.isNavigational = true
        item.action = action
        return item
    }
}
