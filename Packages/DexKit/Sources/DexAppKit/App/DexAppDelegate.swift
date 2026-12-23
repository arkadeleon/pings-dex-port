//
//  DexAppDelegate.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The shared application delegate for every Ping's Dex macOS app.
///
/// Each app configures a `DexAppConfiguration` and calls `DexAppDelegate.run(configuration:)`
/// from its `@main` entry point.
@MainActor
public final class DexAppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    public static var shared: DexAppDelegate? {
        NSApp.delegate as? DexAppDelegate
    }

    public let configuration: any DexAppConfiguration
    public let database: Result<Database, DatabaseError>
    public let settings: DexSettings

    /// Shared app-level context for document windows, utility panels, and sheets outside `DexWindowContext`.
    public var appContext: DexAppContext {
        DexAppContext(
            database: database,
            settings: settings,
            openDestination: { [weak self] destination in
                self?.show(destination: destination)
            }
        )
    }

    /// The open main windows. A window controller is released when its window closes.
    private var windowControllers: [DexMainWindowController] = []

    private lazy var settingsWindowController = DexSettingsWindowController(
        settings: settings,
        showsDisplaySettings: configuration.showsDisplaySettings,
        additionalGeneralRows: configuration.makeAdditionalGeneralSettingsRows(),
        additionalTabs: configuration.makeAdditionalSettingsTabs()
    )

    public init(
        configuration: any DexAppConfiguration,
        database: Result<Database, DatabaseError>? = nil,
        settings: DexSettings? = nil
    ) {
        self.configuration = configuration
        self.database = database ?? Database.open(
            resourceName: configuration.databaseResourceName,
            bundle: configuration.databaseBundle
        )
        self.settings = settings ?? .shared
        super.init()
    }

    /// Starts the app without a main nib: the database, menu, and windows are configured in code.
    public static func run(
        configuration: any DexAppConfiguration,
        database: Result<Database, DatabaseError>? = nil,
        settings: DexSettings? = nil
    ) -> Never {
        configuration.setupBeforeLaunch()
        let application = NSApplication.shared
        let delegate = DexAppDelegate(configuration: configuration, database: database, settings: settings)
        application.delegate = delegate
        application.run()
        fatalError("NSApplication.run() returned unexpectedly")
    }

    public func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = DexMainMenu.make(extensions: configuration.menuExtensions)
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        if windowControllers.isEmpty && NSDocumentController.shared.documents.isEmpty {
            openWindow()
        }
    }

    public func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        false
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openWindow()
        }
        return true
    }

    public func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    // MARK: Windows

    /// Opens a main window at `destination`, as a new tab of `window` when one is given.
    @discardableResult
    public func openWindow(
        at destination: DexDestination? = nil,
        tabbedWith window: NSWindow? = nil
    ) -> DexMainWindowController {
        let resolvedDestination = destination ?? DexDestination(moduleID: configuration.defaultModuleID)
        let controller = DexMainWindowController(
            configuration: configuration,
            destination: resolvedDestination,
            database: database,
            settings: settings
        )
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
                let topLeft = NSPoint(x: frontWindow.frame.minX, y: frontWindow.frame.maxY)
                newWindow.cascadeTopLeft(from: frontWindow.cascadeTopLeft(from: topLeft))
            }
            controller.showWindow(nil)
        }
        return controller
    }

    /// Creates and registers a main window controller for AppKit state restoration.
    /// AppKit positions, tabs, and orders the returned window after decoding its restorable state.
    public func restoreMainWindow(withIdentifier identifier: NSUserInterfaceItemIdentifier) -> DexMainWindowController {
        let controller = DexMainWindowController(
            configuration: configuration,
            destination: DexDestination(moduleID: configuration.defaultModuleID),
            database: database,
            settings: settings,
            identifier: identifier
        )
        windowControllers.append(controller)
        controller.onClose = { [weak self, unowned controller] in
            self?.windowControllers.removeAll { $0 === controller }
        }
        return controller
    }

    /// Opens `destination` in the frontmost main window, or a new one if none is open.
    public func show(destination: DexDestination) {
        if let controller = windowControllers.first(where: { $0.window === NSApp.mainWindow }) ?? windowControllers.last {
            controller.navigator.go(to: destination)
            controller.showWindow(nil)
        } else {
            openWindow(at: destination)
        }
    }

    /// File ▸ New Window.
    @objc public func newWindow(_ sender: Any?) {
        openWindow()
    }

    // MARK: Settings

    /// App ▸ About.
    @objc public func showAboutPanel(_ sender: Any?) {
        configuration.showAboutPanel()
    }

    /// App ▸ Settings… (⌘,).
    @objc public func showSettingsWindow(_ sender: Any?) {
        settingsWindowController.showWindow(sender)
    }

    /// View ▸ Game Data Language ▸ a language.
    @objc public func selectGameLanguage(_ sender: NSMenuItem) {
        if let language = GameLanguage(rawValue: sender.tag) {
            settings.gameLanguage = language
        }
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(selectGameLanguage(_:)) {
            menuItem.state = menuItem.tag == settings.gameLanguage.rawValue ? .on : .off
        }
        return true
    }
}
