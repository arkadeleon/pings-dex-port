//
//  WeaponDetail.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation
import MHDexKit

/// A weapon's detail beyond its list row: sharpness and the class-specific fields.
struct WeaponDetail: RowDecodable, Hashable, Sendable {
    let weapon: Weapon
    /// Stored sharpness gauge (with Sharpness +1 when `handicraftExtends` is true).
    let sharpness: Sharpness?
    let handicraftExtends: Bool
    let pictureName: String

    let shellType: String?
    let shellTypeID: Int
    let phial: String?
    let phialID: Int
    let notes: [Int]
    let reloadSpeed: String?
    let recoil: String?
    let deviation: String?
    let arcShot: String?
    let arcShotID: Int
    let chargeShots: [String?]

    init(row: Row) throws(DatabaseError) {
        weapon = try Weapon(row: row)
        let sharpness = Sharpness(code: try row.string("Sharp"))
        self.sharpness = sharpness?.isEmpty == false ? sharpness : nil
        handicraftExtends = try row.int("SharpP1") == 1
        pictureName = try row.string("Wpn_ImgFile")

        func name(_ column: String) throws(DatabaseError) -> String? {
            let value = try row.string(column)
            return value == "---" || value.isEmpty ? nil : value
        }
        shellType = try name("GLShotType_Name")
        shellTypeID = try row.int("GLShotType_ID")
        phial = try name("AxePhial_Name")
        phialID = try row.int("AxePhial_ID")
        var notes: [Int] = []
        for n in 1...3 {
            let note = try row.int("HHNote\(n)_ID")
            if note > 0 {
                notes.append(note)
            }
        }
        self.notes = notes
        reloadSpeed = try name("GunReloadSpd_Name")
        recoil = try name("GunRecoil_Name")
        deviation = try name("GunSteadiness_Name")
        arcShot = try name("BowShot_Name")
        arcShotID = try row.int("BowShot_ID")
        var chargeShots: [String?] = []
        for n in 1...4 {
            chargeShots.append(try name("BowShotType\(n)_Name"))
        }
        self.chargeShots = chargeShots
    }

    /// The gauge at Handicraft +0 or +1. MH3G stores the +1 gauge when `handicraftExtends` is true.
    func sharpness(handicraft level: Int) -> Sharpness? {
        guard let sharpness, handicraftExtends else { return sharpness }
        let clamped = min(max(level, 0), 1)
        return sharpness.trimmed(by: (1 - clamped) * 5)
    }
}

enum WeaponDetailQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [WeaponDetail] {
        try await database.fetch(WeaponDetail.self, select(language) + " ORDER BY A.Wpn_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> WeaponDetail? {
        try await database.fetchFirst(WeaponDetail.self, select(language) + " WHERE A.Wpn_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        func lookup(_ table: String, _ alias: String, on column: String) -> String {
            "JOIN ID_Wpn_\(table) AS \(alias) ON A.\(column) = \(alias).Wpn_\(table)_ID"
        }
        func name(_ table: String, _ alias: String, as label: String) -> String {
            "\(alias).\(language.column("Wpn_\(table)_")) AS \(label)"
        }
        let spAtk = language.column("Wpn_SpAtk_")
        return """
            SELECT A.Wpn_ID, Wpn_Type_ID, B.\(language.column("Wpn_Name_")) AS Wpn_Name, Child, Rare, Atk,
                   SpAtk1_ID, SpAtk1_Pt, S1.\(spAtk) AS SpAtk1_Name, SpAtk2_ID, SpAtk2_Pt, S2.\(spAtk) AS SpAtk2_Name,
                   Affinity, Def, Slot, ProPx, LvUpPx, Sharp, SharpP1, A.Wpn_ImgFile, A.GLShotType_ID, A.AxePhial_ID, A.BowShot_ID,
                   \(name("ShotType", "C", as: "GLShotType_Name")), \(name("AxePhial", "D", as: "AxePhial_Name")),
                   HHNote1_ID, HHNote2_ID, HHNote3_ID,
                   \(name("GunReloadSpd", "E", as: "GunReloadSpd_Name")), \(name("GunRecoil", "F", as: "GunRecoil_Name")),
                   \(name("GunSteadiness", "G", as: "GunSteadiness_Name")), \(name("BowShot", "H", as: "BowShot_Name")),
                   \(name("ShotType", "I", as: "BowShotType1_Name")), \(name("ShotType", "J", as: "BowShotType2_Name")),
                   \(name("ShotType", "K", as: "BowShotType3_Name")), \(name("ShotType", "L", as: "BowShotType4_Name"))
            FROM DB_Wpn AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_SpAtk AS S1 ON A.SpAtk1_ID = S1.Wpn_SpAtk_ID
            JOIN ID_Wpn_SpAtk AS S2 ON A.SpAtk2_ID = S2.Wpn_SpAtk_ID
            \(lookup("ShotType", "C", on: "GLShotType_ID"))
            \(lookup("AxePhial", "D", on: "AxePhial_ID"))
            \(lookup("GunReloadSpd", "E", on: "GunReloadSpd_ID"))
            \(lookup("GunRecoil", "F", on: "GunRecoil_ID"))
            \(lookup("GunSteadiness", "G", on: "GunSteadiness_ID"))
            \(lookup("BowShot", "H", on: "BowShot_ID"))
            \(lookup("ShotType", "I", on: "BowShotType1_ID"))
            \(lookup("ShotType", "J", on: "BowShotType2_ID"))
            \(lookup("ShotType", "K", on: "BowShotType3_ID"))
            \(lookup("ShotType", "L", on: "BowShotType4_ID"))
            """
    }
}

/// The tables of a weapon's detail: upgrade tree links, materials, load info, and horn melodies.
enum WeaponDetailSection: CaseIterable, Sendable {
    case upgradesFrom
    case upgradesTo
    case produce
    case upgrade
    case lightBowgunAmmo
    case heavyBowgunAmmo
    case bowCoatings
    case melodies

    var title: String {
        switch self {
        case .upgradesFrom: String(localized: "Upgrades From")
        case .upgradesTo: String(localized: "Upgrades To")
        case .produce: String(localized: "Produce", table: "Dex")
        case .upgrade: String(localized: "Upgrade", table: "Dex")
        case .lightBowgunAmmo, .heavyBowgunAmmo, .bowCoatings: String(localized: "LoadInfo", table: "Dex")
        case .melodies: String(localized: "HornSong", table: "Dex")
        }
    }

    var autosaveName: String {
        "WeaponDetail.\(self)"
    }

    func applies(to type: WeaponType) -> Bool {
        switch self {
        case .upgradesFrom, .upgradesTo, .produce, .upgrade: true
        case .lightBowgunAmmo: type == .lightBowgun
        case .heavyBowgunAmmo: type == .heavyBowgun
        case .bowCoatings: type == .bow
        case .melodies: type == .huntingHorn
        }
    }

    var columns: [DetailColumn] {
        let item = DetailColumn.name("Item", title: String(localized: "Item", table: "Dex"), width: 180)
        let ammo: [DetailColumn] = [
            item,
            .number("LoadQty", title: String(localized: "LoadQty", table: "Dex"), width: 64),
            .number("LoadQtyP", title: String(localized: "LoadQtyUnlock", table: "Dex"), width: 54),
            .number("Max", title: String(localized: "Quantity", table: "Dex")),
        ]
        return switch self {
        case .upgradesFrom, .upgradesTo: [
            .name("Weapon", title: String(localized: "Weapon", table: "Dex"), width: 200),
            .number("Rare", title: String(localized: "Rare", table: "Dex")),
            .number("Atk", title: String(localized: "Attack", table: "Dex"), width: 54),
        ]
        case .produce, .upgrade: [
            item,
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ]
        case .lightBowgunAmmo: ammo + [
            .number("SpFireQty", title: String(localized: "RapidFire", table: "Dex"), width: 70),
            .text("Wait", title: String(localized: "Wait", table: "Dex"), width: 60),
        ]
        case .heavyBowgunAmmo: ammo + [
            .number("SpFireQty", title: String(localized: "CrouchingFire", table: "Dex"), width: 100),
        ]
        case .bowCoatings: ammo
        case .melodies: [
            .number("Number", title: "#", width: 30),
            .name("Effect", title: String(localized: "RecitalEffect", table: "Dex"), width: 200),
        ] + (1...4).map { n in
            DetailColumn(id: "Note\(n)", title: String(localized: "Note \(n)"), width: 26, showsTitle: false)
        }
        }
    }

    func rows(weaponID: Int, tree: WeaponTree, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        switch self {
        case .upgradesFrom, .upgradesTo:
            let ids = self == .upgradesFrom ? tree.parent(of: weaponID).map { [$0] } ?? [] : tree.children(of: weaponID)
            return try await WeaponQueries.find(ids, in: database, language: language).enumerated().map { index, weapon in
                DetailRow(
                    index: index,
                    values: [.icon(weapon.iconName, weapon.name), .number(weapon.rarity), .dashedNumber(weapon.attack)],
                    links: [0 : Destination(module: .weapon, entryID: weapon.id)]
                )
            }
        case .produce, .upgrade:
            return try await rows(sql: """
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Region
                FROM DB_ItmtoWpn AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Wpn_ID = ? AND A.Type = '\(self == .produce ? "P" : "U")' ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                let rawName = try row.string("Itm_Name")
                let region = try row.string("Region")
                let name = region == "J" && !rawName.contains("[JP]") ? "\(rawName) [JP]" : rawName
                return (
                    [.icon(String(format: "Itm_%04d", itemID), name), .number(try row.int("Qty"))],
                    [0 : Destination(module: .item, entryID: itemID)]
                )
            }
        case .lightBowgunAmmo, .heavyBowgunAmmo, .bowCoatings:
            return try await rows(sql: """
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, LoadQty, LoadQtyP, Max, SpFireQty,
                       C.\(language.column("Wpn_RapidFireGap_")) AS RapidFireGap_Name
                FROM DB_Wpn_Gun AS A
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                JOIN ID_Wpn_RapidFireGap AS C ON A.RapidFireGap_ID = C.Wpn_RapidFireGap_ID
                WHERE A.Wpn_ID = ? AND (LoadQty > 0 OR LoadQtyP > 0) ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                var values: [DetailValue] = [
                    .icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")),
                    .dashedNumber(try row.int("LoadQty")),
                    .dashedNumber(try row.int("LoadQtyP")),
                    .dashedNumber(try row.int("Max")),
                ]
                if self != .bowCoatings {
                    values.append(.dashedNumber(try row.int("SpFireQty")))
                }
                if self == .lightBowgunAmmo {
                    let wait = try row.string("RapidFireGap_Name")
                    values.append(.text(wait == "---" ? "–" : wait))
                }
                return (values, [0 : Destination(module: .item, entryID: itemID)])
            }
        case .melodies:
            return try await rows(sql: """
                SELECT A.HHSong_ID, C.\(language.column("Wpn_RecitalEffect_")) AS RecitalEffect_Name,
                       Note1_ID, Note2_ID, Note3_ID, Note4_ID
                FROM DB_HHSongtoWpn AS A
                JOIN DB_HHSong AS B ON A.HHSong_ID = B.HHSong_ID
                JOIN ID_Wpn_RecitalEffect AS C ON B.RecitalEffect_ID = C.Wpn_RecitalEffect_ID
                WHERE A.Wpn_ID = ? ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let songID = try row.int("HHSong_ID")
                var values: [DetailValue] = [.number(songID), .text(try row.string("RecitalEffect_Name"))]
                for n in 1...4 {
                    let note = try row.int("Note\(n)_ID")
                    values.append(note > 0 ? .icon(HornNote.iconName(note), "", accessibilityLabel: HornNote.name(note)) : .text(""))
                }
                return (values, [1 : Destination(module: .hornMelody, entryID: songID)])
            }
        }
    }

    private func rows(
        sql: String,
        _ weaponID: Int,
        in database: Database,
        makeRow: (Row) throws(DatabaseError) -> ([DetailValue], [Int : Destination])
    ) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows(sql, [SQLValue(weaponID)]).enumerated().map { index, row throws(DatabaseError) in
            let (values, links) = try makeRow(row)
            return DetailRow(index: index, values: values, links: links)
        }
    }
}

/// A hunting horn note (`HHNote_1`…`HHNote_8`).
enum HornNote {
    static let ids = 1...8

    static func iconName(_ id: Int) -> String {
        "HHNote_\(id)"
    }

    static func name(_ id: Int) -> String {
        String(localized: "Note \(id)")
    }
}
