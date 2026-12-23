//
//  DexAppContext.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/12/22.
//

import Foundation

/// App-level dependencies for document windows, utility panels, and sheets that live outside
/// a single main window's `DexWindowContext`.
@MainActor
public struct DexAppContext {
    public let database: Result<Database, DatabaseError>
    public let settings: DexSettings
    private let openDestination: (DexDestination) -> Void

    /// The running app's shared context, backed by `DexAppDelegate.shared`.
    public static var current: DexAppContext {
        if let delegate = DexAppDelegate.shared {
            return delegate.appContext
        }
        return DexAppContext(
            database: .failure(.notFound("database")),
            settings: .shared,
            openDestination: { _ in }
        )
    }

    public init(
        database: Result<Database, DatabaseError>,
        settings: DexSettings,
        openDestination: @escaping (DexDestination) -> Void = { destination in
            DexAppDelegate.shared?.show(destination: destination)
        }
    ) {
        self.database = database
        self.settings = settings
        self.openDestination = openDestination
    }

    /// Opens `destination` in the frontmost main window, or a new one if none is open.
    public func show(destination: DexDestination) {
        openDestination(destination)
    }
}
