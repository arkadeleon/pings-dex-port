//
//  AppSettings.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// The app's settings, shared by every window and kept in user defaults.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    /// The language of game data. The interface follows the system language instead.
    var gameLanguage: GameLanguage {
        didSet { defaults.set(gameLanguage.rawValue, forKey: Keys.gameLanguage) }
    }

    /// Hide detail sections that have no rows (the Windows app's "Hide Empty Panels").
    var hidesEmptySections: Bool {
        didSet { defaults.set(hidesEmptySections, forKey: Keys.hidesEmptySections) }
    }

    /// List filter options by name instead of game order (the Windows app's
    /// "Sort Filter Lists Alphabetically").
    var sortsFilterOptionsByName: Bool {
        didSet { defaults.set(sortsFilterOptionsByName, forKey: Keys.sortsFilterOptionsByName) }
    }

    /// The Handicraft level (0–2) weapon sharpness is shown at, in the list and the detail,
    /// as the exe's +0 / +1 / +2 radios pick it.
    var weaponHandicraftLevel: Int {
        didSet { defaults.set(weaponHandicraftLevel, forKey: Keys.weaponHandicraftLevel) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        gameLanguage = defaults.object(forKey: Keys.gameLanguage)
            .flatMap { $0 as? Int }
            .flatMap(GameLanguage.init(rawValue:))
            ?? .preferred()
        hidesEmptySections = defaults.object(forKey: Keys.hidesEmptySections) as? Bool ?? true
        sortsFilterOptionsByName = defaults.bool(forKey: Keys.sortsFilterOptionsByName)
        weaponHandicraftLevel = min(max(defaults.integer(forKey: Keys.weaponHandicraftLevel), 0), 2)
    }

    private enum Keys {
        static let gameLanguage = "GameLanguage"
        static let hidesEmptySections = "HidesEmptySections"
        static let sortsFilterOptionsByName = "SortsFilterOptionsByName"
        static let weaponHandicraftLevel = "WeaponHandicraftLevel"
    }
}
