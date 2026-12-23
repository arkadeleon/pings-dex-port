//
//  ArmorSetWindowController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit

/// Window controller for an `.mh4gset` `ArmorSetDocument`.
final class ArmorSetWindowController: NSWindowController, NSToolbarDelegate {
    private let splitViewController: ArmorSetSplitViewController

    private enum ToolbarID {
        static let toolbar = NSToolbar.Identifier("ArmorSetToolbar")
        static let copyCode = NSToolbarItem.Identifier("CopySetCode")
        static let importCode = NSToolbarItem.Identifier("ImportSetCode")
        static let togglePicker = NSToolbarItem.Identifier("TogglePicker")
    }

    init(document: ArmorSetDocument) {
        self.splitViewController = ArmorSetSplitViewController(document: document)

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
        guard let doc = document as? ArmorSetDocument else { return }
        let code = doc.model.armorSet.exportSetCode()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
    }

    @objc private func importSetCode(_ sender: Any?) {
        guard let doc = document as? ArmorSetDocument, let window else { return }

        let alert = NSAlert()
        alert.messageText = String(localized: "Import Set Code")
        alert.informativeText = String(localized: "Paste a 31-number Ping’s MH4G Dex set code.")
        alert.addButton(withTitle: String(localized: "Import"))
        alert.addButton(withTitle: String(localized: "Cancel"))

        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 340, height: 24))
        field.placeholderString = "0,0,0,0,..."
        if let paste = NSPasteboard.general.string(forType: .string), paste.contains(",") {
            field.stringValue = paste.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        alert.accessoryView = field

        alert.beginSheetModal(for: window) { response in
            guard response == .alertFirstButtonReturn else { return }
            let raw = field.stringValue
            guard let parsed = ArmorSet(setCode: raw) else {
                let err = NSAlert()
                err.alertStyle = .warning
                err.messageText = String(localized: "Invalid Set Code")
                err.informativeText = String(localized: "The code must contain 31 comma-separated integers.")
                err.beginSheetModal(for: window)
                return
            }
            doc.updateSet(actionName: String(localized: "Import Set Code")) { set in
                set = parsed
            }
        }
    }

    // MARK: - NSToolbarDelegate

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .flexibleSpace,
            ToolbarID.copyCode,
            ToolbarID.importCode,
            ToolbarID.togglePicker,
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .flexibleSpace,
            .space,
            ToolbarID.copyCode,
            ToolbarID.importCode,
            ToolbarID.togglePicker,
        ]
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.target = self
        switch itemIdentifier {
        case ToolbarID.copyCode:
            item.label = String(localized: "Copy Set Code")
            item.toolTip = String(localized: "Copy Ping’s Dex Set Code to Clipboard")
            item.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: item.label)
            item.action = #selector(copySetCode(_:))
        case ToolbarID.importCode:
            item.label = String(localized: "Import Set Code")
            item.toolTip = String(localized: "Import a Ping’s Dex Set Code")
            item.image = NSImage(systemSymbolName: "square.and.arrow.down", accessibilityDescription: item.label)
            item.action = #selector(importSetCode(_:))
        case ToolbarID.togglePicker:
            item.label = String(localized: "Toggle Picker")
            item.toolTip = String(localized: "Show or Hide the Equipment Picker")
            item.image = NSImage(systemSymbolName: "sidebar.right", accessibilityDescription: item.label)
            item.action = #selector(togglePicker(_:))
        default:
            return nil
        }
        return item
    }
}
