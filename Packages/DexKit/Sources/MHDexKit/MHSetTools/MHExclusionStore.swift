//
//  MHExclusionStore.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import Foundation
import Observation

/// Persistent blacklist of excluded armor and decoration IDs for the Armor Set Finder
/// (`Form_Dex_Asf_Excl`). Stored in Application Support with undo support.
@MainActor
@Observable
public final class MHExclusionStore {
    public static let shared = MHExclusionStore()

    nonisolated struct Snapshot: Codable, Equatable, Sendable {
        var excludedArmorIDs: Set<Int> = []
        var excludedJewelIDs: Set<Int> = []
    }

    public private(set) var excludedArmorIDs: Set<Int> = []
    public private(set) var excludedJewelIDs: Set<Int> = []
    private(set) var lastSaveError: Error?

    let fileURL: URL

    public static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = Bundle.main.bundleIdentifier ?? MHSetToolsConfiguration.current.defaultStorageFolder
        return base.appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent("exclusions.json", isDirectory: false)
    }

    var snapshot: Snapshot {
        Snapshot(excludedArmorIDs: excludedArmorIDs, excludedJewelIDs: excludedJewelIDs)
    }

    public init(fileURL: URL = MHExclusionStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    // MARK: - Mutations

    func excludeArmor(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedArmorIDs.formUnion(ids)
        apply(next, actionName: String(localized: "Add", bundle: .module), undoManager: undoManager)
    }

    func includeArmor(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedArmorIDs.subtract(ids)
        apply(next, actionName: String(localized: "Remove", bundle: .module), undoManager: undoManager)
    }

    public func invertArmor(allIDs: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedArmorIDs = allIDs.subtracting(next.excludedArmorIDs)
        apply(next, actionName: String(localized: "Invert", bundle: .module), undoManager: undoManager)
    }

    func excludeJewels(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedJewelIDs.formUnion(ids)
        apply(next, actionName: String(localized: "Add", bundle: .module), undoManager: undoManager)
    }

    func includeJewels(_ ids: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedJewelIDs.subtract(ids)
        apply(next, actionName: String(localized: "Remove", bundle: .module), undoManager: undoManager)
    }

    public func invertJewels(allIDs: Set<Int>, undoManager: UndoManager?) {
        var next = snapshot
        next.excludedJewelIDs = allIDs.subtracting(next.excludedJewelIDs)
        apply(next, actionName: String(localized: "Invert", bundle: .module), undoManager: undoManager)
    }

    public func clearAll(undoManager: UndoManager?) {
        apply(Snapshot(), actionName: String(localized: "Clear Blacklist", bundle: .module), undoManager: undoManager)
    }

    private func apply(_ next: Snapshot, actionName: String, undoManager: UndoManager?) {
        let previous = snapshot
        guard next != previous else { return }
        excludedArmorIDs = next.excludedArmorIDs
        excludedJewelIDs = next.excludedJewelIDs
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
            excludedJewelIDs = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoded = try JSONDecoder().decode(Snapshot.self, from: data)
            excludedArmorIDs = decoded.excludedArmorIDs
            excludedJewelIDs = decoded.excludedJewelIDs
        } catch {
            excludedArmorIDs = []
            excludedJewelIDs = []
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
