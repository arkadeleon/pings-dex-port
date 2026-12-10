//
//  Navigator.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// What a window shows: a module, and the entry selected in it.
nonisolated struct Destination: Hashable, Codable, Sendable {
    var module: Module
    /// The selected entry's ID in the module's own table, such as `Itm_ID` for items.
    var entryID: Int?
    /// An item name to prefill in the Location detail's inline gathering filter when jumping
    /// from an item's gathering table.
    var itemFilter: String? = nil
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

    /// Per-module count incremented on explicit cross-link navigation (`go(to:)`), not sidebar
    /// switches or back/forward, so the target module clears its search and filters.
    private(set) var linkNavigations: [Module: Int] = [:]

    var canGoBack: Bool { !backHistory.isEmpty }
    var canGoForward: Bool { !forwardHistory.isEmpty }

    /// Each module's last selection, restored when the user returns to the module.
    @ObservationIgnored private var lastEntryIDs: [Module: Int] = [:]

    private static let historyLimit = 100

    init(destination: Destination = Destination(module: .monster)) {
        self.destination = destination
        lastEntryIDs[destination.module] = destination.entryID
    }

    /// Each module's last selected entry ID, for window state restoration.
    var savedLastEntryIDs: [Module: Int] {
        lastEntryIDs
    }

    /// Restores a window's navigation state from state restoration without triggering cross-link
    /// filter resets.
    func restore(
        destination: Destination,
        backHistory: [Destination],
        forwardHistory: [Destination],
        lastEntryIDs: [Module: Int]
    ) {
        self.lastEntryIDs = lastEntryIDs
        self.backHistory = Array(backHistory.suffix(Self.historyLimit))
        self.forwardHistory = Array(forwardHistory.suffix(Self.historyLimit))
        self.destination = destination
    }

    /// How many explicit cross-link navigations have targeted `module` in this window.
    func linkNavigationCount(for module: Module) -> Int {
        linkNavigations[module, default: 0]
    }

    /// Follows a cross-link to `destination`, recording the current one for Back and
    /// signaling the target module to reset its search and filters.
    func go(to destination: Destination) {
        navigate(to: destination, isLink: true)
    }

    /// Switches to `module`, showing the entry last selected there while keeping its filters.
    func show(_ module: Module) {
        navigate(to: Destination(module: module, entryID: lastEntryIDs[module]), isLink: false)
    }

    private func navigate(to destination: Destination, isLink: Bool) {
        if destination == self.destination {
            if isLink {
                linkNavigations[destination.module, default: 0] += 1
            }
            return
        }
        backHistory.append(self.destination)
        if backHistory.count > Self.historyLimit {
            backHistory.removeFirst()
        }
        forwardHistory.removeAll()
        self.destination = destination
        if isLink {
            linkNavigations[destination.module, default: 0] += 1
        }
    }

    /// Selects an entry in the current module without recording history.
    func select(entryID: Int?) {
        guard entryID != destination.entryID || destination.itemFilter != nil else { return }
        destination.entryID = entryID
        destination.itemFilter = nil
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
