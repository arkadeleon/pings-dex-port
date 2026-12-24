//
//  MHRArmorSetDocument.swift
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
final class MHRArmorSetModel {
    var armorSet: MHRArmorSet

    init(armorSet: MHRArmorSet = MHRArmorSet()) {
        self.armorSet = armorSet
    }
}

/// An `.mhrsset` document representing a custom MHRS armor set, supporting autosave,
/// Versions, Open Recent, and full `UndoManager` undo/redo.
public final class MHRArmorSetDocument: NSDocument {
    public static var fileType: String { MHRSetToolsConfiguration.current.documentFileType }

    let model = MHRArmorSetModel()

    public override nonisolated class var autosavesInPlace: Bool {
        true
    }

    public override func makeWindowControllers() {
        let controller = MHRArmorSetWindowController(document: self)
        addWindowController(controller)
    }

    public override nonisolated func data(ofType typeName: String) throws -> Data {
        let snapshot = MainActor.assumeIsolated { model.armorSet }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(snapshot)
    }

    public override nonisolated func read(from data: Data, ofType typeName: String) throws {
        let decoded = try JSONDecoder().decode(MHRArmorSet.self, from: data)
        MainActor.assumeIsolated {
            model.armorSet = decoded
        }
    }

    /// Applies `mutation` to `model.armorSet` and registers an undo/redo step.
    func updateSet(actionName: String, _ mutation: (inout MHRArmorSet) -> Void) {
        let previous = model.armorSet
        var next = previous
        mutation(&next)
        guard next != previous else { return }
        applySet(next, previous: previous, actionName: actionName)
    }

    private func applySet(_ newSet: MHRArmorSet, previous: MHRArmorSet, actionName: String) {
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
public final class MHRArmorSetDocumentController: NSDocumentController {
    public override var defaultType: String? {
        MHRArmorSetDocument.fileType
    }

    public override func newDocument(_ sender: Any?) {
        do {
            let document = try makeUntitledDocument(ofType: MHRArmorSetDocument.fileType)
            addDocument(document)
            document.makeWindowControllers()
            document.showWindows()
        } catch {
            presentError(error)
        }
    }

    /// Creates and displays a new untitled `.mhrsset` document pre-populated with `armorSet`.
    func openNewDocument(with armorSet: MHRArmorSet) {
        do {
            let document = try makeUntitledDocument(ofType: MHRArmorSetDocument.fileType)
            if let setDocument = document as? MHRArmorSetDocument {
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
