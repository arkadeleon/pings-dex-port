//
//  PokeSettings.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import Foundation
import Observation

/// Poké Dex–specific settings beyond `DexSettings`.
@MainActor
@Observable
final class PokeSettings {
    static let shared = PokeSettings()

    /// The active game version group used for Pokémon and Move learnset tables (`DB_PM_MV<id>`).
    var gameVersion: GameVersion {
        didSet { defaults.set(gameVersion.rawValue, forKey: Keys.gameVersion) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.integer(forKey: Keys.gameVersion)
        gameVersion = GameVersion(rawValue: stored) ?? .default
    }

    private enum Keys {
        static let gameVersion = "GameVersion"
    }
}
