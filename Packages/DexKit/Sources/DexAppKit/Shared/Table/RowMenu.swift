//
//  RowMenu.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A row's context menu: Open in New Tab and Open in New Window when the row leads somewhere,
/// then Copy.
@MainActor
public func makeRowMenu(opening destination: DexDestination?, copyingFrom tableView: some RowCommands) -> NSMenu {
    let menu = NSMenu()
    if let destination {
        for (title, action) in [
            (String(localized: "Open in New Tab", bundle: .module), #selector(DexActions.openInNewTab(_:))),
            (String(localized: "Open in New Window", bundle: .module), #selector(DexActions.openInNewWindow(_:))),
        ] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.representedObject = DestinationBox(destination)
            menu.addItem(item)
        }
        menu.addItem(.separator())
    }
    let copy = NSMenuItem(title: String(localized: "Copy", bundle: .module), action: #selector(NSText.copy(_:)), keyEquivalent: "")
    copy.target = tableView
    menu.addItem(copy)
    return menu
}

/// Follows a link from a row: in this window, recording history, or in a new tab when ⌘ is
/// held, as in Safari.
@MainActor
public func open(_ destination: DexDestination, from view: NSView, navigator: DexNavigator) {
    if NSApp.currentEvent?.modifierFlags.contains(.command) == true {
        let item = NSMenuItem()
        item.representedObject = DestinationBox(destination)
        NSApp.sendAction(#selector(DexActions.openInNewTab(_:)), to: nil, from: item)
    } else {
        navigator.go(to: destination)
    }
}

/// A `DexDestination` carried by a menu item's `representedObject`.
@MainActor
public final class DestinationBox: NSObject {
    public let destination: DexDestination

    public init(_ destination: DexDestination) {
        self.destination = destination
    }
}
