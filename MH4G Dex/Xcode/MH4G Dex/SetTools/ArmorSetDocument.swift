//
//  ArmorSetDocument.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import Observation

/// Observable state wrapper around `ArmorSetDocument` so AppKit controllers can track
/// changes via `Observations` and `viewWillLayout()`.
@MainActor
@Observable
final class ArmorSetModel {
    var armorSet: ArmorSet

    init(armorSet: ArmorSet = ArmorSet()) {
        self.armorSet = armorSet
    }
}

/// An `.mh4gset` document representing a custom MH4G armor set, supporting autosave,
/// Versions, Open Recent, and full `UndoManager` undo/redo.
final class ArmorSetDocument: NSDocument {
    static let fileType = "com.github.arkadeleon.mh4g-dex.armorset"

    let model = ArmorSetModel()

    override nonisolated class var autosavesInPlace: Bool {
        true
    }

    override func makeWindowControllers() {
        let controller = ArmorSetWindowController(document: self)
        addWindowController(controller)
    }

    override nonisolated func data(ofType typeName: String) throws -> Data {
        let snapshot = MainActor.assumeIsolated { model.armorSet }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(snapshot)
    }

    override nonisolated func read(from data: Data, ofType typeName: String) throws {
        let decoded = try JSONDecoder().decode(ArmorSet.self, from: data)
        MainActor.assumeIsolated {
            model.armorSet = decoded
        }
    }

    /// Applies `mutation` to `model.armorSet` and registers an undo/redo step.
    func updateSet(actionName: String, _ mutation: (inout ArmorSet) -> Void) {
        let previous = model.armorSet
        var next = previous
        mutation(&next)
        guard next != previous else { return }
        applySet(next, previous: previous, actionName: actionName)
    }

    private func applySet(_ newSet: ArmorSet, previous: ArmorSet, actionName: String) {
        model.armorSet = newSet
        undoManager?.registerUndo(withTarget: self) { target in
            target.applySet(previous, previous: newSet, actionName: actionName)
        }
        if let undoManager, !undoManager.isUndoing {
            undoManager.setActionName(actionName)
        }
    }
}

/// Custom `NSDocumentController` so `.mh4gset` documents integrate with Open, Open Recent,
/// and File ▸ New Armor Set without launching a blank document on app startup.
final class ArmorSetDocumentController: NSDocumentController {
    override var defaultType: String? {
        ArmorSetDocument.fileType
    }

    override func newDocument(_ sender: Any?) {
        do {
            let document = try makeUntitledDocument(ofType: ArmorSetDocument.fileType)
            addDocument(document)
            document.makeWindowControllers()
            document.showWindows()
        } catch {
            presentError(error)
        }
    }

    /// Creates and displays a new untitled `.mh4gset` document pre-populated with `armorSet`.
    func openNewDocument(with armorSet: ArmorSet) {
        do {
            let document = try makeUntitledDocument(ofType: ArmorSetDocument.fileType)
            if let setDocument = document as? ArmorSetDocument {
                setDocument.model.armorSet = armorSet
            }
            addDocument(document)
            document.makeWindowControllers()
            document.showWindows()
        } catch {
            presentError(error)
        }
    }
}
