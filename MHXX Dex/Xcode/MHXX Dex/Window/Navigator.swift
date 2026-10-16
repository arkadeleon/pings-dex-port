//
//  Navigator.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// What a window shows: a module, and the entry selected in it.
nonisolated struct Destination: Hashable, Sendable {
    var module: Module
    /// The selected entry's ID in the module's own table, such as `Itm_ID` for items.
    var entryID: Int?
}

/// One window's navigation: where it is, and its back and forward history.
///
/// Like a browser, history records where the user went (another module or a cross-link),
/// not every row they clicked: selecting in the list replaces the current destination.
@Observable
final class Navigator {
    private(set) var destination: Destination {
        didSet { lastEntryIDs[destination.module] = destination.entryID }
    }

    private(set) var backHistory: [Destination] = []
    private(set) var forwardHistory: [Destination] = []

    var canGoBack: Bool { !backHistory.isEmpty }
    var canGoForward: Bool { !forwardHistory.isEmpty }

    /// Each module's last selection, restored when the user returns to the module.
    @ObservationIgnored private var lastEntryIDs: [Module: Int] = [:]

    private static let historyLimit = 100

    init(destination: Destination = Destination(module: .monster)) {
        self.destination = destination
        lastEntryIDs[destination.module] = destination.entryID
    }

    /// Goes to `destination`, recording the current one for Back.
    func go(to destination: Destination) {
        guard destination != self.destination else { return }
        backHistory.append(self.destination)
        if backHistory.count > Self.historyLimit {
            backHistory.removeFirst()
        }
        forwardHistory.removeAll()
        self.destination = destination
    }

    /// Switches to `module`, showing the entry last selected there.
    func show(_ module: Module) {
        go(to: Destination(module: module, entryID: lastEntryIDs[module]))
    }

    /// Selects an entry in the current module without recording history.
    func select(entryID: Int?) {
        guard entryID != destination.entryID else { return }
        destination.entryID = entryID
    }

    func goBack() {
        guard let previous = backHistory.popLast() else { return }
        forwardHistory.append(destination)
        destination = previous
    }

    func goForward() {
        guard let next = forwardHistory.popLast() else { return }
        backHistory.append(destination)
        destination = next
    }
}
