//
//  MainMenu.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// Actions the app defines, sent to the first responder by menu items and toolbar buttons.
/// Declared here so their selectors can be named before every responder implements them.
@objc protocol DexActions {
    func newWindow(_ sender: Any?)
    func showSettingsWindow(_ sender: Any?)
    /// The My Talismans window (form `v`).
    func showTalismansWindow(_ sender: Any?)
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
enum MainMenu {
    static func make() -> NSMenu {
        let mainMenu = NSMenu()
        for menu in [appMenu(), fileMenu(), editMenu(), viewMenu(), goMenu(), windowMenu(), helpMenu()] {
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
        menu.addItem(item(String(localized: "About \(appName)"), #selector(DexActions.showAboutPanel(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Settings…"), #selector(DexActions.showSettingsWindow(_:)), ","))
        menu.addItem(.separator())

        let services = NSMenu(title: String(localized: "Services"))
        let servicesItem = NSMenuItem(title: services.title, action: nil, keyEquivalent: "")
        servicesItem.submenu = services
        NSApp.servicesMenu = services
        menu.addItem(servicesItem)
        menu.addItem(.separator())

        menu.addItem(item(String(localized: "Hide \(appName)"), #selector(NSApplication.hide(_:)), "h"))
        menu.addItem(item(String(localized: "Hide Others"), #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        menu.addItem(item(String(localized: "Show All"), #selector(NSApplication.unhideAllApplications(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Quit \(appName)"), #selector(NSApplication.terminate(_:)), "q"))
        return menu
    }

    private static func fileMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "File"))
        menu.addItem(item(String(localized: "New Window"), #selector(DexActions.newWindow(_:)), "n"))
        menu.addItem(item(String(localized: "New Tab"), #selector(NSResponder.newWindowForTab(_:)), "t"))
        menu.addItem(item(String(localized: "New Armor Set"), #selector(NSDocumentController.newDocument(_:)), "n", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Open…"), #selector(NSDocumentController.openDocument(_:)), "o"))
        let openRecent = NSMenu(title: String(localized: "Open Recent"))
        openRecent.addItem(item(String(localized: "Clear Menu"), #selector(NSDocumentController.clearRecentDocuments(_:))))
        let openRecentItem = NSMenuItem(title: openRecent.title, action: nil, keyEquivalent: "")
        openRecentItem.submenu = openRecent
        menu.addItem(openRecentItem)
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Close"), #selector(NSWindow.performClose(_:)), "w"))
        menu.addItem(item(String(localized: "Save…"), #selector(NSDocument.save(_:)), "s"))
        menu.addItem(item(String(localized: "Duplicate"), #selector(NSDocument.duplicate(_:)), "s", [.command, .shift]))
        menu.addItem(item(String(localized: "Revert to Saved"), #selector(NSDocument.revertToSaved(_:))))
        return menu
    }

    private static func editMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Edit"))
        menu.addItem(item(String(localized: "Undo"), Selector(("undo:")), "z"))
        menu.addItem(item(String(localized: "Redo"), Selector(("redo:")), "z", [.command, .shift]))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Cut"), #selector(NSText.cut(_:)), "x"))
        menu.addItem(item(String(localized: "Copy"), #selector(NSText.copy(_:)), "c"))
        menu.addItem(item(String(localized: "Paste"), #selector(NSText.paste(_:)), "v"))
        menu.addItem(item(String(localized: "Delete"), #selector(NSText.delete(_:))))
        menu.addItem(item(String(localized: "Select All"), #selector(NSText.selectAll(_:)), "a"))
        menu.addItem(.separator())

        let find = NSMenu(title: String(localized: "Find"))
        find.addItem(item(String(localized: "Find…"), #selector(NSResponder.performTextFinderAction(_:)), "f",
                          tag: NSTextFinder.Action.showFindInterface.rawValue))
        let findItem = NSMenuItem(title: find.title, action: nil, keyEquivalent: "")
        findItem.submenu = find
        menu.addItem(findItem)
        return menu
    }

    private static func viewMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "View"))
        menu.addItem(item(String(localized: "Show Toolbar"), #selector(NSWindow.toggleToolbarShown(_:)), "t", [.command, .option]))
        menu.addItem(item(String(localized: "Customize Toolbar…"), #selector(NSWindow.runToolbarCustomizationPalette(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Show Sidebar"), #selector(NSSplitViewController.toggleSidebar(_:)), "s", [.command, .control]))
        menu.addItem(.separator())

        let languages = NSMenu(title: String(localized: "Game Data Language"))
        for language in GameLanguage.allCases {
            languages.addItem(item(language.nativeName, #selector(DexActions.selectGameLanguage(_:)), tag: language.rawValue))
        }
        let languagesItem = NSMenuItem(title: languages.title, action: nil, keyEquivalent: "")
        languagesItem.submenu = languages
        menu.addItem(languagesItem)
        menu.addItem(item(String(localized: "Filter…"), #selector(DexActions.showFilter(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Enter Full Screen"), #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]))
        return menu
    }

    private static func goMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Go"))
        menu.addItem(item(String(localized: "Back"), #selector(DexActions.goBack(_:)), "["))
        menu.addItem(item(String(localized: "Forward"), #selector(DexActions.goForward(_:)), "]"))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Focus Sidebar"), #selector(DexActions.focusSidebar(_:)), "1", [.command, .option]))
        menu.addItem(item(String(localized: "Focus List"), #selector(DexActions.focusList(_:)), "2", [.command, .option]))
        menu.addItem(item(String(localized: "Focus Detail"), #selector(DexActions.focusDetail(_:)), "3", [.command, .option]))
        return menu
    }

    private static func windowMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Window"))
        menu.addItem(item(String(localized: "Minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"))
        menu.addItem(item(String(localized: "Zoom"), #selector(NSWindow.performZoom(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "MyTalisman", table: "Dex"), #selector(DexActions.showTalismansWindow(_:))))
        menu.addItem(.separator())
        menu.addItem(item(String(localized: "Bring All to Front"), #selector(NSApplication.arrangeInFront(_:))))
        NSApp.windowsMenu = menu
        return menu
    }

    /// Holds only the menu search field that AppKit adds; the app has no help book.
    private static func helpMenu() -> NSMenu {
        let menu = NSMenu(title: String(localized: "Help"))
        NSApp.helpMenu = menu
        return menu
    }

    // MARK: Helpers

    private static func item(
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
