//
//  WeaponSpecifics.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// The class-specific columns of `DB_Wpn`, with their localized names.
/// Values a class doesn't use are `nil` (−1 / "---" in the data).
nonisolated struct WeaponSpecifics: RowDecodable, Hashable {
    /// Gunlance shell type and level, e.g. "Wide Lv2".
    let gunlanceShot: String?
    /// Switch Axe or Charge Blade phial.
    let phial: String?
    /// Insect Glaive kinsect type (cutting or blunt).
    let kinsectType: String?
    /// Hunting Horn note IDs (`HHNote_n` icons), three for a horn.
    let hornNotes: [Int]
    let reloadSpeed: String?
    let recoil: String?
    let deviation: String?
    /// Bow arc shot.
    let arcShot: String?
    /// Bow charge-level shots, charge 1 first.
    let chargeShots: [String]

    init(row: Row) throws(DatabaseError) {
        func name(_ column: String) throws(DatabaseError) -> String? {
            guard let value = try row.optionalString(column), !value.isEmpty, value != "---" else {
                return nil
            }
            return value
        }
        gunlanceShot = try name("GLShotType_Name")
        phial = try name("AxePhial_Name")
        kinsectType = try name("ISKinsectType_Name")
        var notes: [Int] = []
        for n in 1...3 {
            let id = try row.int("HHNote\(n)_ID")
            if id > 0 {
                notes.append(id)
            }
        }
        hornNotes = notes
        reloadSpeed = try name("GunReloadSpd_Name")
        recoil = try name("GunRecoil_Name")
        deviation = try name("GunSteadiness_Name")
        arcShot = try name("BowShot_Name")
        var shots: [String] = []
        for n in 1...4 {
            if let shot = try name("BowShotType\(n)_Name") {
                shots.append(shot)
            }
        }
        chargeShots = shots
    }

    /// Mirrors the name joins of the Windows app's weapon query (form `t`).
    static func find(_ id: Weapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> WeaponSpecifics? {
        func join(_ table: String, _ alias: String, on column: String) -> String {
            "LEFT JOIN ID_Wpn_\(table) AS \(alias) ON A.\(column) = \(alias).Wpn_\(table)_ID"
        }
        func name(_ table: String, _ alias: String, as label: String) -> String {
            "\(alias).\(language.column(prefix: "Wpn_\(table)_")) AS \(label)"
        }
        return try await database.queryFirst("""
            SELECT \(name("ShotType", "C", as: "GLShotType_Name")), \(name("AxePhial", "D", as: "AxePhial_Name")),
                   \(name("ISKinsectType", "M", as: "ISKinsectType_Name")),
                   HHNote1_ID, HHNote2_ID, HHNote3_ID,
                   \(name("GunReloadSpd", "E", as: "GunReloadSpd_Name")), \(name("GunRecoil", "F", as: "GunRecoil_Name")),
                   \(name("GunSteadiness", "G", as: "GunSteadiness_Name")), \(name("BowShot", "H", as: "BowShot_Name")),
                   \(name("ShotType", "I", as: "BowShotType1_Name")), \(name("ShotType", "J", as: "BowShotType2_Name")),
                   \(name("ShotType", "K", as: "BowShotType3_Name")), \(name("ShotType", "L", as: "BowShotType4_Name"))
            FROM DB_Wpn AS A
            \(join("ShotType", "C", on: "GLShotType_ID"))
            \(join("AxePhial", "D", on: "AxePhial_ID"))
            \(join("ISKinsectType", "M", on: "ISKinsectType_ID"))
            \(join("GunReloadSpd", "E", on: "GunReloadSpd_ID"))
            \(join("GunRecoil", "F", on: "GunRecoil_ID"))
            \(join("GunSteadiness", "G", on: "GunSteadiness_ID"))
            \(join("BowShot", "H", on: "BowShot_ID"))
            \(join("ShotType", "I", on: "BowShotType1_ID"))
            \(join("ShotType", "J", on: "BowShotType2_ID"))
            \(join("ShotType", "K", on: "BowShotType3_ID"))
            \(join("ShotType", "L", on: "BowShotType4_ID"))
            WHERE A.Wpn_ID = ?
            """, [SQLValue(id)])
    }
}

/// One bowgun ammo or bow coating a weapon can use (`DB_Wpn_Gun`).
nonisolated struct WeaponAmmo: RowDecodable, Identifiable, Hashable {
    let id: Int
    let itemID: Item.ID
    let name: String
    /// Rounds per load (bowguns) or usable coatings; 0 when it needs unlocking.
    let loadQuantity: Int
    /// The load once unlocked by a skill, or 0.
    let unlockedLoadQuantity: Int
    /// Rapid fire (light) or crouching fire (heavy) shots, or `nil`.
    let specialFireQuantity: Int?
    /// The rapid-fire wait, e.g. "Avg.", or `nil`.
    let rapidFireWait: String?

    var iconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        itemID = try row.int("Itm_ID")
        name = try row.string("Itm_Name")
        loadQuantity = try row.int("LoadQty")
        unlockedLoadQuantity = try row.int("LoadQtyP")
        let special = try row.int("SpFireQty")
        specialFireQuantity = special > 0 ? special : nil
        let wait = try row.optionalString("RapidFireGap_Name")
        rapidFireWait = wait.flatMap { $0.isEmpty || $0 == "---" ? nil : $0 }
    }

    /// Mirrors the Windows app's ammo query.
    static func all(for weaponID: Weapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [WeaponAmmo] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, LoadQty, LoadQtyP, SpFireQty,
                   C.\(language.column(prefix: "Wpn_RapidFireGap_")) AS RapidFireGap_Name
            FROM DB_Wpn_Gun AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_Wpn_RapidFireGap AS C ON A.RapidFireGap_ID = C.Wpn_RapidFireGap_ID
            WHERE A.Wpn_ID = ? AND (LoadQty > 0 OR LoadQtyP > 0)
            ORDER BY A.ID
            """, [SQLValue(weaponID)])
    }
}

/// A melody a hunting horn can play (`DB_HHSongtoWpn` + `DB_HHSong`).
nonisolated struct HornMelody: RowDecodable, Identifiable, Hashable {
    let id: Int
    let effect: String
    /// Note IDs, in playing order.
    let notes: [Int]

    init(row: Row) throws(DatabaseError) {
        id = try row.int("HHSong_ID")
        effect = try row.string("RecitalEffect_Name")
        var notes: [Int] = []
        for n in 1...4 {
            let note = try row.int("Note\(n)_ID")
            if note > 0 {
                notes.append(note)
            }
        }
        self.notes = notes
    }

    /// Mirrors the Windows app's per-horn melody query.
    static func all(for weaponID: Weapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [HornMelody] {
        try await database.query("""
            SELECT A.HHSong_ID, C.\(language.column(prefix: "Wpn_RecitalEffect_")) AS RecitalEffect_Name,
                   Note1_ID, Note2_ID, Note3_ID, Note4_ID
            FROM DB_HHSongtoWpn AS A
            JOIN DB_HHSong AS B ON A.HHSong_ID = B.HHSong_ID
            JOIN ID_Wpn_RecitalEffect AS C ON B.RecitalEffect_ID = C.Wpn_RecitalEffect_ID
            WHERE A.Wpn_ID = ?
            ORDER BY A.ID
            """, [SQLValue(weaponID)])
    }
}
