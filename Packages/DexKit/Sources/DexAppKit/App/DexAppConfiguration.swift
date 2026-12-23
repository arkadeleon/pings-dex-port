//
//  DexAppConfiguration.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/12/10.
//

import AppKit

/// Optional menu items injected by a specific Dex app into the standard macOS menu bar.
public struct DexMenuExtensions {
    /// Extra items inserted into File menu after New Tab (for example, document commands).
    public var fileMenuItems: @MainActor () -> [NSMenuItem]
    /// Extra items inserted into View menu after Game Data Language (for example, Game Version).
    public var viewMenuItems: @MainActor () -> [NSMenuItem]
    /// Extra items inserted into Window menu before Bring All to Front (for example, My Talisman).
    public var windowMenuItems: @MainActor () -> [NSMenuItem]
    /// Extra items inserted into Help menu (for example, online Wiki links).
    public var helpMenuItems: @MainActor () -> [NSMenuItem]

    public init(
        fileMenuItems: @escaping @MainActor () -> [NSMenuItem] = { [] },
        viewMenuItems: @escaping @MainActor () -> [NSMenuItem] = { [] },
        windowMenuItems: @escaping @MainActor () -> [NSMenuItem] = { [] },
        helpMenuItems: @escaping @MainActor () -> [NSMenuItem] = { [] }
    ) {
        self.fileMenuItems = fileMenuItems
        self.viewMenuItems = viewMenuItems
        self.windowMenuItems = windowMenuItems
        self.helpMenuItems = helpMenuItems
    }
}

/// The declarative app manifest that drives `DexAppDelegate`, `DexMainWindowController`,
/// `DexSidebarViewController`, `DexMainMenu`, and `DexSettingsWindowController`.
@MainActor
public protocol DexAppConfiguration: AnyObject {
    /// The SQLite resource filename (without `.sqlite`) inside `databaseBundle`.
    var databaseResourceName: String { get }
    var databaseBundle: Bundle { get }
    /// The initial module shown when opening a new window.
    var defaultModuleID: DexModuleID { get }
    /// The titled module sections displayed in the sidebar.
    var sidebarSections: [DexSidebarSection] { get }
    /// Whether General Settings shows "Hide Empty Panels" and "Sort Filter Lists Alphabetically".
    var showsDisplaySettings: Bool { get }
    /// Optional app-specific menu items added to the standard macOS menu bar.
    var menuExtensions: DexMenuExtensions { get }
    /// Structured credits rendered in the standard About panel when `showAboutPanel()` is not overridden.
    var aboutInfo: DexAboutInfo? { get }

    /// Called before `NSApplication.shared.run()`, for example to install a custom `NSDocumentController`.
    func setupBeforeLaunch()
    /// Builds the module controller for `moduleID` inside one window.
    func makeModuleController(for moduleID: DexModuleID, context: DexWindowContext) -> any DexModuleController
    /// Optional window-level toolbar accessory shared across multiple modules in one window.
    func makeWindowToolbarAccessory(context: DexWindowContext) -> WindowToolbarAccessory?
    /// Presents the app's About panel.
    func showAboutPanel()
    /// Extra labeled rows appended to the General settings pane.
    func makeAdditionalGeneralSettingsRows() -> [DexSettingsRow]
    /// Extra toolbar tabs added to the Settings window after General.
    func makeAdditionalSettingsTabs() -> [NSTabViewItem]
}

public extension DexAppConfiguration {
    var databaseBundle: Bundle { .main }
    var showsDisplaySettings: Bool { true }
    var menuExtensions: DexMenuExtensions { DexMenuExtensions() }
    var aboutInfo: DexAboutInfo? { nil }

    func setupBeforeLaunch() {}
    func makeWindowToolbarAccessory(context: DexWindowContext) -> WindowToolbarAccessory? { nil }
    func showAboutPanel() {
        if let aboutInfo {
            DexAboutPanel.show(aboutInfo)
        } else {
            NSApp.orderFrontStandardAboutPanel(nil)
        }
    }
    func makeAdditionalGeneralSettingsRows() -> [DexSettingsRow] { [] }
    func makeAdditionalSettingsTabs() -> [NSTabViewItem] { [] }

    /// Looks up a module descriptor across `sidebarSections`.
    func descriptor(for moduleID: DexModuleID) -> DexModuleDescriptor? {
        for section in sidebarSections {
            if let descriptor = section.modules.first(where: { $0.id == moduleID }) {
                return descriptor
            }
        }
        return nil
    }
}
