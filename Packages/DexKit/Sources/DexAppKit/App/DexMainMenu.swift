//
//  DexMainMenu.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// Actions the Dex shell defines, sent to the first responder by menu items and toolbar buttons.
@MainActor
@objc public protocol DexActions {
    func newWindow(_ sender: Any?)
    func showSettingsWindow(_ sender: Any?)
    /// The About panel with the original Dex's credits.
    func showAboutPanel(_ sender: Any?)
    /// Sets the game data language to the sender's tag, a `GameLanguage` raw value.
    func selectGameLanguage(_ sender: NSMenuItem)
    func goBack(_ sender: Any?)
    func goForward(_ sender: Any?)
    func focusSidebar(_ sender: Any?)
    func focusList(_ sender: Any?)
    func focusDetail(_ sender: Any?)
    /// Shows the current list's filter popover.
    func showFilter(_ sender: Any?)
    /// Opens the sender's `DestinationBox` in a new tab or window.
    func openInNewTab(_ sender: NSMenuItem)
    func openInNewWindow(_ sender: NSMenuItem)
}

/// The main menu, built in code. Items send their actions to the first responder, so each
/// is enabled only when something in the responder chain handles it.
@MainActor
public enum DexMainMenu {
    public static func make(extensions: DexMenuExtensions = DexMenuExtensions()) -> NSMenu {
        let mainMenu = NSMenu()
        for menu in [
            appMenu(),
            fileMenu(extraItems: extensions.fileMenuItems()),
            editMenu(),
            viewMenu(extraItems: extensions.viewMenuItems()),
            goMenu(),
            windowMenu(extraItems: extensions.windowMenuItems()),
            helpMenu(extraItems: extensions.helpMenuItems()),
        ] {
            let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
            mainMenu.addItem(item)
        }
        return mainMenu
    }

    private static var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? ProcessInfo.processInfo.processName
    }

    // MARK: Menus

    private static func appMenu() -> NSMenu {
        let menu = NSMenu(title: appName)
        menu.addItem(item(String(localized: "About \(appName)", bundle: .module), #selector(DexActions.showAboutPanel(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Settings…", bundle: .module), #selector(DexActions.showSettingsWindow(_:)), ","))
        menu.addItem(.separator())

        let services = NSMenu(title: String(localized: "Services", bundle: .module))
        let servicesItem = NSMenuItem(title: services.title, action: nil, keyEquivalent: "")
        servicesItem.submenu = services
        NSApp.servicesMenu = services
        menu.addItem(servicesItem)
        menu.addItem(.separator())

        menu.addItem(item(String(localized: "Hide \(appName)", bundle: .module), #selector(NSApplication.hide(_:)), "h"))
        menu.addItem(item(String(localized: "Hide Others", bundle: .module), #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        menu.addItem(item(String(localized: "Show All", bundle: .module), #selector(NSApplication.unhideAllApplications(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Quit \(appName)", bundle: .module), #selector(NSApplication.terminate(_:)), "q"))
        return menu
    }

    private static func fileMenu(extraItems: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu(title: String(localized: "File", bundle: .module))
        menu.addItem(item(String(localized: "New Window", bundle: .module), #selector(DexActions.newWindow(_:)), "n"))
        menu.addItem(item(String(localized: "New Tab", bundle: .module), #selector(NSResponder.newWindowForTab(_:)), "t"))
        for extra in extraItems {
            menu.addItem(extra)
        }
        if !extraItems.isEmpty {
            // App provided document items (which typically include Close/Save or a trailing separator);
            // ensure Close is still present if the app didn't supply one.
            let hasClose = extraItems.contains { $0.action == #selector(NSWindow.performClose(_:)) }
            if !hasClose {
                menu.addItem(.separator())
                menu.addItem(item(String(localized: "Close", bundle: .module), #selector(NSWindow.performClose(_:)), "w"))
            }
        } else {
            menu.addItem(.separator())
            menu.addItem(item(String(localized: "Close", bundle: .module), #selector(NSWindow.performClose(_:)), "w"))
        }
        return menu
    }

    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Edit", bundle: .module))
        menu.addItem(item(String(localized: "Undo", bundle: .module), Selector(("undo:")), "z"))
        menu.addItem(item(String(localized: "Redo", bundle: .module), Selector(("redo:")), "z", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Cut", bundle: .module), #selector(NSText.cut(_:)), "x"))
        menu.addItem(item(String(localized: "Copy", bundle: .module), #selector(NSText.copy(_:)), "c"))
        menu.addItem(item(String(localized: "Paste", bundle: .module), #selector(NSText.paste(_:)), "v"))
        menu.addItem(item(String(localized: "Delete", bundle: .module), #selector(NSText.delete(_:))))
        menu.addItem(item(String(localized: "Select All", bundle: .module), #selector(NSText.selectAll(_:)), "a"))
        menu.addItem(.separator())

        let find = NSMenu(title: String(localized: "Find", bundle: .module))
        find.addItem(item(String(localized: "Find…", bundle: .module), #selector(NSResponder.performTextFinderAction(_:)), "f",
                          tag: NSTextFinder.Action.showFindInterface.rawValue))
        let findItem = NSMenuItem(title: find.title, action: nil, keyEquivalent: "")
        findItem.submenu = find
        menu.addItem(findItem)
        return menu
    }

    private static func viewMenu(extraItems: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu(title: String(localized: "View", bundle: .module))
        menu.addItem(item(String(localized: "Show Toolbar", bundle: .module), #selector(NSWindow.toggleToolbarShown(_:)), "t", [.command, .option]))
        menu.addItem(item(String(localized: "Customize Toolbar…", bundle: .module), #selector(NSWindow.runToolbarCustomizationPalette(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Show Sidebar", bundle: .module), #selector(NSSplitViewController.toggleSidebar(_:)), "s", [.command, .control]))
        menu.addItem(.separator())

        let languages = NSMenu(title: String(localized: "Game Data Language", bundle: .module))
        for language in GameLanguage.allCases {
            languages.addItem(item(language.nativeName, #selector(DexActions.selectGameLanguage(_:)), tag: language.rawValue))
        }
        let languagesItem = NSMenuItem(title: languages.title, action: nil, keyEquivalent: "")
        languagesItem.submenu = languages
        menu.addItem(languagesItem)
        for extra in extraItems {
            menu.addItem(extra)
        }
        menu.addItem(item(String(localized: "Filter…", bundle: .module), #selector(DexActions.showFilter(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Enter Full Screen", bundle: .module), #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]))
        return menu
    }

    private static func goMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Go", bundle: .module))
        menu.addItem(item(String(localized: "Back", bundle: .module), #selector(DexActions.goBack(_:)), "["))
        menu.addItem(item(String(localized: "Forward", bundle: .module), #selector(DexActions.goForward(_:)), "]"))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Focus Sidebar", bundle: .module), #selector(DexActions.focusSidebar(_:)), "1", [.command, .option]))
        menu.addItem(item(String(localized: "Focus List", bundle: .module), #selector(DexActions.focusList(_:)), "2", [.command, .option]))
        menu.addItem(item(String(localized: "Focus Detail", bundle: .module), #selector(DexActions.focusDetail(_:)), "3", [.command, .option]))
        return menu
    }

    private static func windowMenu(extraItems: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu(title: String(localized: "Window", bundle: .module))
        menu.addItem(item(String(localized: "Minimize", bundle: .module), #selector(NSWindow.performMiniaturize(_:)), "m"))
        menu.addItem(item(String(localized: "Zoom", bundle: .module), #selector(NSWindow.performZoom(_:))))
        menu.addItem(.separator())
        if !extraItems.isEmpty {
            for extra in extraItems {
                menu.addItem(extra)
            }
            menu.addItem(.separator())
        }
        menu.addItem(item(String(localized: "Bring All to Front", bundle: .module), #selector(NSApplication.arrangeInFront(_:))))
        NSApp.windowsMenu = menu
        return menu
    }

    /// Holds the menu search field that AppKit adds, plus any app-specific help links.
    private static func helpMenu(extraItems: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu(title: String(localized: "Help", bundle: .module))
        for extra in extraItems {
            menu.addItem(extra)
        }
        NSApp.helpMenu = menu
        return menu
    }

    // MARK: Helpers

    public static func item(
        _ title: String,
        _ action: Selector,
        _ keyEquivalent: String = "",
        _ modifiers: NSEvent.ModifierFlags = .command,
        tag: Int = 0
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.keyEquivalentModifierMask = modifiers
        item.tag = tag
        return item
    }
}
