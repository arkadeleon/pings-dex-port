//
//  MHArmorSetWindowController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit

/// Window controller for an `.mh4gset` `ArmorSetDocument`.
public final class MHArmorSetWindowController: NSWindowController, NSToolbarDelegate {
    private let splitViewController: MHArmorSetSplitViewController

    private enum ToolbarID {
        static let toolbar = NSToolbar.Identifier("ArmorSetToolbar")
        static let copyCode = NSToolbarItem.Identifier("CopySetCode")
        static let importCode = NSToolbarItem.Identifier("ImportSetCode")
        static let togglePicker = NSToolbarItem.Identifier("TogglePicker")
    }

    public init(document: MHArmorSetDocument) {
        self.splitViewController = MHArmorSetSplitViewController(document: document)

        let window = NSWindow(contentViewController: splitViewController)
        window.setContentSize(NSSize(width: 1180, height: 680))
        window.minSize = NSSize(width: 960, height: 520)
        window.titleVisibility = .visible
        window.styleMask.insert(.fullSizeContentView)
        window.toolbarStyle = .unified
        window.setFrameAutosaveName("ArmorSetWindow")

        super.init(window: window)

        let toolbar = NSToolbar(identifier: ToolbarID.toolbar)
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Actions

    @objc private func togglePicker(_ sender: Any?) {
        splitViewController.togglePicker()
    }

    @objc private func copySetCode(_ sender: Any?) {
        guard let doc = document as? MHArmorSetDocument else { return }
        let code = doc.model.armorSet.exportSetCode()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
    }

    @objc private func importSetCode(_ sender: Any?) {
        guard let doc = document as? MHArmorSetDocument, let window else { return }

        let alert = NSAlert()
        alert.messageText = String(localized: "Import Set Code", bundle: .module)
        alert.informativeText = String(localized: "Paste a 31-number Ping’s \(MHSetToolsConfiguration.current.gameShortName) Dex set code.", bundle: .module)
        alert.addButton(withTitle: String(localized: "Import", bundle: .module))
        alert.addButton(withTitle: String(localized: "Cancel", bundle: .module))

        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 24))
        field.placeholderString = "0,0,0,0,..."
        if let paste = NSPasteboard.general.string(forType: .string), paste.contains(",") {
            field.stringValue = paste.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        alert.accessoryView = field

        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            let raw = field.stringValue
            guard let parsed = MHArmorSet(setCode: raw) else {
                let err = NSAlert()
                err.alertStyle = .warning
                err.messageText = String(localized: "Invalid Set Code", bundle: .module)
                err.informativeText = String(localized: "The code must contain 31 comma-separated integers.", bundle: .module)
                err.beginSheetModal(for: window)
                return
            }
            doc.updateSet(actionName: String(localized: "Import Set Code", bundle: .module)) { set in
                set = parsed
            }
        }
    }

    // MARK: - NSToolbarDelegate

    public func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .flexibleSpace,
            ToolbarID.copyCode,
            ToolbarID.importCode,
            ToolbarID.togglePicker,
        ]
    }

    public func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .flexibleSpace,
            .space,
            ToolbarID.copyCode,
            ToolbarID.importCode,
            ToolbarID.togglePicker,
        ]
    }

    public func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.target = self
        switch itemIdentifier {
        case ToolbarID.copyCode:
            item.label = String(localized: "Copy Set Code", bundle: .module)
            item.toolTip = String(localized: "Copy Ping’s Dex Set Code to Clipboard", bundle: .module)
            item.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: item.label)
            item.action = #selector(copySetCode(_:))
        case ToolbarID.importCode:
            item.label = String(localized: "Import Set Code", bundle: .module)
            item.toolTip = String(localized: "Import a Ping’s Dex Set Code", bundle: .module)
            item.image = NSImage(systemSymbolName: "square.and.arrow.down", accessibilityDescription: item.label)
            item.action = #selector(importSetCode(_:))
        case ToolbarID.togglePicker:
            item.label = String(localized: "Toggle Picker", bundle: .module)
            item.toolTip = String(localized: "Show or Hide the Equipment Picker", bundle: .module)
            item.image = NSImage(systemSymbolName: "sidebar.right", accessibilityDescription: item.label)
            item.action = #selector(togglePicker(_:))
        default:
            return nil
        }
        return item
    }
}
