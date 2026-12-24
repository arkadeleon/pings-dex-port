//
//  DexNavigator.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// One window's navigation: where it is, and its back and forward history.
///
/// Like a browser, history records where the user went (another module or a cross-link),
/// not every row they clicked: selecting in the list replaces the current destination.
@MainActor
@Observable
public final class DexNavigator {
    public private(set) var destination: DexDestination {
        didSet { lastEntryIDs[destination.moduleID] = destination.entryID }
    }

    public private(set) var backHistory: [DexDestination] = []
    public private(set) var forwardHistory: [DexDestination] = []

    /// Per-module count incremented on explicit cross-link navigation (`go(to:)`), not sidebar
    /// switches or back/forward, so the target module clears its search and filters.
    public private(set) var linkNavigations: [DexModuleID : Int] = [:]

    public var canGoBack: Bool { !backHistory.isEmpty }
    public var canGoForward: Bool { !forwardHistory.isEmpty }

    /// Each module's last selection, restored when the user returns to the module.
    @ObservationIgnored private var lastEntryIDs: [DexModuleID : Int] = [:]

    private static let historyLimit = 100

    public init(destination: DexDestination) {
        self.destination = destination
        lastEntryIDs[destination.moduleID] = destination.entryID
    }

    /// Each module's last selected entry ID, for window state restoration.
    public var savedLastEntryIDs: [DexModuleID : Int] {
        lastEntryIDs
    }

    /// Restores a window's navigation state from state restoration without triggering cross-link
    /// filter resets.
    public func restore(
        destination: DexDestination,
        backHistory: [DexDestination],
        forwardHistory: [DexDestination],
        lastEntryIDs: [DexModuleID : Int]
    ) {
        self.lastEntryIDs = lastEntryIDs
        self.backHistory = Array(backHistory.suffix(Self.historyLimit))
        self.forwardHistory = Array(forwardHistory.suffix(Self.historyLimit))
        self.destination = destination
    }

    /// How many explicit cross-link navigations have targeted `moduleID` in this window.
    public func linkNavigationCount(for moduleID: DexModuleID) -> Int {
        linkNavigations[moduleID, default: 0]
    }

    /// Follows a cross-link to `destination`, recording the current one for Back and
    /// signaling the target module to reset its search and filters.
    public func go(to destination: DexDestination) {
        navigate(to: destination, isLink: true)
    }

    /// Switches to `moduleID`, showing the entry last selected there while keeping its filters.
    public func show(_ moduleID: DexModuleID) {
        navigate(to: DexDestination(moduleID: moduleID, entryID: lastEntryIDs[moduleID]), isLink: false)
    }

    private func navigate(to destination: DexDestination, isLink: Bool) {
        if destination == self.destination {
            if isLink {
                linkNavigations[destination.moduleID, default: 0] += 1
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
            linkNavigations[destination.moduleID, default: 0] += 1
        }
    }

    /// Selects an entry in the current module without recording history.
    public func select(entryID: Int?) {
        guard entryID != destination.entryID || destination.itemFilter != nil else { return }
        destination.entryID = entryID
        destination.itemFilter = nil
    }

    public func goBack() {
        guard let previous = backHistory.popLast() else { return }
        forwardHistory.append(destination)
        destination = previous
    }

    public func goForward() {
        guard let next = forwardHistory.popLast() else { return }
        backHistory.append(destination)
        destination = next
    }
}
