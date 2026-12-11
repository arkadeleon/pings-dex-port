//
//  DexSettings.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// Universal Dex settings shared across every window and persisted in user defaults.
@MainActor
@Observable
public final class DexSettings {
    public static let shared = DexSettings()

    /// The language of game data. The interface follows the system language instead.
    public var gameLanguage: GameLanguage {
        didSet { defaults.set(gameLanguage.rawValue, forKey: Keys.gameLanguage) }
    }

    /// Hide detail sections that have no rows (the Windows app's "Hide Empty Panels").
    public var hidesEmptySections: Bool {
        didSet { defaults.set(hidesEmptySections, forKey: Keys.hidesEmptySections) }
    }

    /// List filter options by name instead of game order (the Windows app's
    /// "Sort Filter Lists Alphabetically").
    public var sortsFilterOptionsByName: Bool {
        didSet { defaults.set(sortsFilterOptionsByName, forKey: Keys.sortsFilterOptionsByName) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        gameLanguage = defaults.object(forKey: Keys.gameLanguage)
            .flatMap { $0 as? Int }
            .flatMap(GameLanguage.init(rawValue:))
            ?? .preferred()
        hidesEmptySections = defaults.object(forKey: Keys.hidesEmptySections) as? Bool ?? true
        sortsFilterOptionsByName = defaults.bool(forKey: Keys.sortsFilterOptionsByName)
    }

    private enum Keys {
        static let gameLanguage = "GameLanguage"
        static let hidesEmptySections = "HidesEmptySections"
        static let sortsFilterOptionsByName = "SortsFilterOptionsByName"
    }
}
