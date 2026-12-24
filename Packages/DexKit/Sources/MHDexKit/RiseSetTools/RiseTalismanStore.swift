//
//  RiseTalismanStore.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import Foundation
import Observation

/// The user's saved talismans, stored in Application Support and shared by the talisman
/// window, set builder, and set finder. Mutations record undo on the caller's `UndoManager`.
@MainActor
@Observable
final class RiseTalismanStore {
    static let shared = RiseTalismanStore()

    private(set) var talismans: [RiseTalisman] = []
    private(set) var lastSaveError: (any Error)?

    let fileURL: URL

    static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = Bundle.main.bundleIdentifier ?? RiseSetToolsConfiguration.current.defaultStorageFolder
        return base.appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent("talismans.json", isDirectory: false)
    }

    init(fileURL: URL = RiseTalismanStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    // MARK: Mutations

    func add(_ talisman: RiseTalisman, undoManager: UndoManager?) {
        var next = talismans
        next.append(talisman)
        replaceAll(with: next, actionName: String(localized: "AddTalisman", table: "Dex"), undoManager: undoManager)
    }

    func update(_ talisman: RiseTalisman, undoManager: UndoManager?) {
        guard let index = talismans.firstIndex(where: { $0.id == talisman.id }),
              talismans[index] != talisman else {
            return
        }
        var next = talismans
        next[index] = talisman
        replaceAll(with: next, actionName: String(localized: "Edit Talisman", bundle: .module), undoManager: undoManager)
    }

    func delete(ids: Set<UUID>, undoManager: UndoManager?) {
        let next = talismans.filter { !ids.contains($0.id) }
        guard next.count != talismans.count else { return }
        replaceAll(with: next, actionName: String(localized: "Delete Talisman", bundle: .module), undoManager: undoManager)
    }

    func importTalismans(_ imported: [RiseTalisman], replacing: Bool, undoManager: UndoManager?) {
        let next = replacing ? imported : talismans + imported
        guard next != talismans else { return }
        replaceAll(with: next, actionName: String(localized: "Import Talismans", bundle: .module), undoManager: undoManager)
    }

    private func replaceAll(with newTalismans: [RiseTalisman], actionName: String, undoManager: UndoManager?) {
        let previous = talismans
        talismans = newTalismans
        save()
        undoManager?.registerUndo(withTarget: self) { store in
            store.replaceAll(with: previous, actionName: actionName, undoManager: undoManager)
        }
        undoManager?.setActionName(actionName)
    }

    // MARK: Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            talismans = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            talismans = try JSONDecoder().decode([RiseTalisman].self, from: data)
        } catch {
            talismans = []
            lastSaveError = error
        }
    }

    private func save() {
        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(talismans)
            try data.write(to: fileURL, options: .atomic)
            lastSaveError = nil
        } catch {
            lastSaveError = error
        }
    }
}
