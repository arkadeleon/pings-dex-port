//
//  PokeDatabase.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit

/// Opens the bundled `pokedex.sqlite` database once for the app.
enum PokeDatabase {
    static let shared: Result<Database, DatabaseError> = Database.open(resourceName: "pokedex")
}
