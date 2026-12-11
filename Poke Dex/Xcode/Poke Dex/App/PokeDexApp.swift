//
//  PokeDexApp.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit

@main
enum PokeDexApp {
    @MainActor
    static func main() {
        DexAppDelegate.run(configuration: PokeDexConfiguration())
    }
}
