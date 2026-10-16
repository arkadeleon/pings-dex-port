//
//  RowMenu.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A row's context menu: Open in New Tab and Open in New Window when the row leads somewhere,
/// then Copy.
func makeRowMenu(opening destination: Destination?, copyingFrom tableView: DexTableView) -> NSMenu {
    let menu = NSMenu()
    if let destination {
        for (title, action) in [
            (String(localized: "Open in New Tab"), #selector(DexActions.openInNewTab(_:))),
            (String(localized: "Open in New Window"), #selector(DexActions.openInNewWindow(_:))),
        ] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.representedObject = DestinationBox(destination)
            menu.addItem(item)
        }
        menu.addItem(.separator())
    }
    let copy = NSMenuItem(title: String(localized: "Copy"), action: #selector(DexTableView.copy(_:)), keyEquivalent: "")
    copy.target = tableView
    menu.addItem(copy)
    return menu
}

/// Follows a link from a row: in this window, recording history, or in a new tab when ⌘ is
/// held, as in Safari.
func open(_ destination: Destination, from view: NSView, navigator: Navigator) {
    if NSApp.currentEvent?.modifierFlags.contains(.command) == true {
        let item = NSMenuItem()
        item.representedObject = DestinationBox(destination)
        NSApp.sendAction(#selector(DexActions.openInNewTab(_:)), to: nil, from: item)
    } else {
        navigator.go(to: destination)
    }
}

/// A `Destination` carried by a menu item's `representedObject`.
final class DestinationBox: NSObject {
    let destination: Destination

    init(_ destination: Destination) {
        self.destination = destination
    }
}
