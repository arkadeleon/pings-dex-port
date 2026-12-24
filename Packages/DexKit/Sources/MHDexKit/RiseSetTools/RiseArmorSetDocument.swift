//
//  RiseArmorSetDocument.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import Observation

/// Observable state wrapper around `ArmorSetDocument` so AppKit controllers can track
/// changes via `Observations`.
@MainActor
@Observable
final class RiseArmorSetModel {
    var armorSet: RiseArmorSet

    init(armorSet: RiseArmorSet = RiseArmorSet()) {
        self.armorSet = armorSet
    }
}

/// An `.mhrsset` document representing a custom MHRS armor set, supporting autosave,
/// Versions, Open Recent, and full `UndoManager` undo/redo.
public final class RiseArmorSetDocument: NSDocument {
    public static var fileType: String { RiseSetToolsConfiguration.current.documentFileType }

    let model = RiseArmorSetModel()

    public override nonisolated class var autosavesInPlace: Bool {
        true
    }

    public override func makeWindowControllers() {
        let controller = RiseArmorSetWindowController(document: self)
        addWindowController(controller)
    }

    public override nonisolated func data(ofType typeName: String) throws -> Data {
        let snapshot = MainActor.assumeIsolated { model.armorSet }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(snapshot)
    }

    public override nonisolated func read(from data: Data, ofType typeName: String) throws {
        let decoded = try JSONDecoder().decode(RiseArmorSet.self, from: data)
        MainActor.assumeIsolated {
            model.armorSet = decoded
        }
    }

    /// Applies `mutation` to `model.armorSet` and registers an undo/redo step.
    func updateSet(actionName: String, _ mutation: (inout RiseArmorSet) -> Void) {
        let previous = model.armorSet
        var next = previous
        mutation(&next)
        guard next != previous else { return }
        applySet(next, previous: previous, actionName: actionName)
    }

    private func applySet(_ newSet: RiseArmorSet, previous: RiseArmorSet, actionName: String) {
        model.armorSet = newSet
        undoManager?.registerUndo(withTarget: self) { target in
            target.applySet(previous, previous: newSet, actionName: actionName)
        }
        if let undoManager, !undoManager.isUndoing {
            undoManager.setActionName(actionName)
        }
    }
}

/// Custom `NSDocumentController` so `.mhrsset` documents integrate with Open, Open Recent,
/// and File ▸ New Armor Set without launching a blank document on app startup.
public final class RiseArmorSetDocumentController: NSDocumentController {
    public override var defaultType: String? {
        RiseArmorSetDocument.fileType
    }

    public override func newDocument(_ sender: Any?) {
        do {
            let document = try makeUntitledDocument(ofType: RiseArmorSetDocument.fileType)
            addDocument(document)
            document.makeWindowControllers()
            document.showWindows()
        } catch {
            presentError(error)
        }
    }

    /// Creates and displays a new untitled `.mhrsset` document pre-populated with `armorSet`.
    func openNewDocument(with armorSet: RiseArmorSet) {
        do {
            let document = try makeUntitledDocument(ofType: RiseArmorSetDocument.fileType)
            if let setDocument = document as? RiseArmorSetDocument {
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
