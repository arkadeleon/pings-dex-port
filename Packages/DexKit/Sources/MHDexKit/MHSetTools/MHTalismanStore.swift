//
//  MHTalismanStore.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import Foundation
import Observation

/// The user's saved talismans, stored in Application Support and shared by the talisman
/// window, set builder and set finder. Mutations record undo on the caller's `UndoManager`.
@MainActor
@Observable
public final class MHTalismanStore {
    public static let shared = MHTalismanStore()

    public private(set) var talismans: [MHTalisman] = []
    /// Set when the last write to disk fails, so the UI can report it if needed.
    private(set) var lastSaveError: Error?

    let fileURL: URL

    public static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = Bundle.main.bundleIdentifier ?? MHSetToolsConfiguration.current.defaultStorageFolder
        return base.appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent("talismans.json", isDirectory: false)
    }

    public init(fileURL: URL = MHTalismanStore.defaultFileURL) {
        self.fileURL = fileURL
        load()
    }

    // MARK: Mutations

    public func add(_ talisman: MHTalisman, undoManager: UndoManager?) {
        var next = talismans
        next.append(talisman)
        replaceAll(with: next, actionName: String(localized: "Add Talisman", bundle: .module), undoManager: undoManager)
    }

    public func update(_ talisman: MHTalisman, undoManager: UndoManager?) {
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

    func importTalismans(_ imported: [MHTalisman], replacing: Bool, undoManager: UndoManager?) {
        let next = replacing ? imported : talismans + imported
        guard next != talismans else { return }
        replaceAll(with: next, actionName: String(localized: "Import Talismans", bundle: .module), undoManager: undoManager)
    }

    private func replaceAll(with newTalismans: [MHTalisman], actionName: String, undoManager: UndoManager?) {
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
            talismans = try JSONDecoder().decode([MHTalisman].self, from: data)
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
