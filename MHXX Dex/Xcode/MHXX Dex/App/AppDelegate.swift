//
//  AppDelegate.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let settings = AppSettings.shared

    /// The open main windows. A window controller is released when its window closes.
    private var windowControllers: [MainWindowController] = []

    private lazy var settingsWindowController = SettingsWindowController(settings: settings)

    /// Starts the app without a main nib: the menu and windows are built in code.
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.run()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        openWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openWindow()
        }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    // MARK: Windows

    /// Opens a main window at `destination`, as a new tab of `window` when one is given.
    @discardableResult
    func openWindow(at destination: Destination = Destination(module: .monster), tabbedWith window: NSWindow? = nil) -> MainWindowController {
        let controller = MainWindowController(destination: destination)
        windowControllers.append(controller)
        controller.onClose = { [weak self, unowned controller] in
            self?.windowControllers.removeAll { $0 === controller }
        }

        if let window, let newWindow = controller.window {
            window.addTabbedWindow(newWindow, ordered: .above)
            newWindow.makeKeyAndOrderFront(nil)
        } else {
            // Offset a new window from the front one, as document windows do.
            if let frontWindow = NSApp.mainWindow, let newWindow = controller.window {
                // Cascading from its own top-left leaves the front window in place and returns
                // the offset point for the next one.
                let topLeft = NSPoint(x: frontWindow.frame.minX, y: frontWindow.frame.maxY)
                newWindow.cascadeTopLeft(from: frontWindow.cascadeTopLeft(from: topLeft))
            }
            controller.showWindow(nil)
        }
        return controller
    }

    /// File ▸ New Window.
    @objc func newWindow(_ sender: Any?) {
        openWindow()
    }

    // MARK: Settings

    /// MHXX Dex ▸ About MHXX Dex.
    @objc func showAboutPanel(_ sender: Any?) {
        AboutPanel.show()
    }

    /// MHXX Dex ▸ Settings… (⌘,).
    @objc func showSettingsWindow(_ sender: Any?) {
        settingsWindowController.showWindow(sender)
    }

    /// View ▸ Game Data Language ▸ a language.
    @objc func selectGameLanguage(_ sender: NSMenuItem) {
        if let language = GameLanguage(rawValue: sender.tag) {
            settings.gameLanguage = language
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(selectGameLanguage(_:)) {
            menuItem.state = menuItem.tag == settings.gameLanguage.rawValue ? .on : .off
        }
        return true
    }
}
