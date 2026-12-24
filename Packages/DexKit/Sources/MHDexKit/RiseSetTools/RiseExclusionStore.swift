//
//  RiseExclusionStore.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import Foundation
import Observation

/// Persistent blacklist of excluded armor and decoration IDs for the Armor Set Finder.
/// Stored in Application Support with undo support.
@MainActor
@Observable
final class RiseExclusionStore {
    static let shared = RiseExclusionStore()

    nonisolated struct Snapshot: Codable, Equatable, Sendable {
        var excludedArmorIDs: Set<Int> = []
        var excludedDecorationIDs: Set<Int> = []
    }

    private(set) var excludedArmorIDs: Set<Int> = []
    private(set) var excludedDecorationIDs: Set<Int> = []
    private(set) var lastSaveError: (any Error)?

    let fileURL: URL

    static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = Bundle.main.bundleIdentifier ?? RiseSetToolsConfiguration.current.defaultStorageFolder
        return base.appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent("exclusions.json", isDirectory: false)
    }

    var snapshot: Snapshot {
        Snapshot(excludedArmorIDs: excludedArmorIDs, excludedDecorationIDs: excludedDecorationIDs)
    }

    init(fileURL: URL = RiseExclusionStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    // MARK: - Mutations

    func excludeArmor(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedArmorIDs.formUnion(ids)
        apply(next, actionName: String(localized: "AddToBlacklist", table: "Dex"), undoManager: undoManager)
    }

    func includeArmor(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedArmorIDs.subtract(ids)
        apply(next, actionName: String(localized: "RemveFromBlacklist", table: "Dex"), undoManager: undoManager)
    }

    func invertArmor(allIDs: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedArmorIDs = allIDs.subtracting(next.excludedArmorIDs)
        apply(next, actionName: String(localized: "InvertBlacklist", table: "Dex"), undoManager: undoManager)
    }

    func excludeDecorations(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedDecorationIDs.formUnion(ids)
        apply(next, actionName: String(localized: "AddToBlacklist", table: "Dex"), undoManager: undoManager)
    }

    func includeDecorations(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedDecorationIDs.subtract(ids)
        apply(next, actionName: String(localized: "RemveFromBlacklist", table: "Dex"), undoManager: undoManager)
    }

    func invertDecorations(allIDs: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedDecorationIDs = allIDs.subtracting(next.excludedDecorationIDs)
        apply(next, actionName: String(localized: "InvertBlacklist", table: "Dex"), undoManager: undoManager)
    }

    func clearAll(undoManager: UndoManager?) {
        apply(Snapshot(), actionName: String(localized: "Clear Blacklist", bundle: .module), undoManager: undoManager)
    }

    private func apply(_ next: Snapshot, actionName: String, undoManager: UndoManager?) {
        let previous = snapshot
        guard next != previous else { return }
        excludedArmorIDs = next.excludedArmorIDs
        excludedDecorationIDs = next.excludedDecorationIDs
        save()
        undoManager?.registerUndo(withTarget: self) { store in
            store.apply(previous, actionName: actionName, undoManager: undoManager)
        }
        undoManager?.setActionName(actionName)
    }

    // MARK: - Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            excludedArmorIDs = []
            excludedDecorationIDs = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoded = try JSONDecoder().decode(Snapshot.self, from: data)
            excludedArmorIDs = decoded.excludedArmorIDs
            excludedDecorationIDs = decoded.excludedDecorationIDs
        } catch {
            excludedArmorIDs = []
            excludedDecorationIDs = []
            lastSaveError = error
        }
    }

    private func save() {
        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(snapshot)
            try data.write(to: fileURL, options: .atomic)
            lastSaveError = nil
        } catch {
            lastSaveError = error
        }
    }
}
