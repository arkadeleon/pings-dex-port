//
//  WeaponDetail.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// A melee weapon's sharpness gauge.
nonisolated struct Sharpness: Hashable, Sendable {
    /// Lengths of red, orange, yellow, green, blue, white and purple, in game units.
    let segments: [Int]

    var isEmpty: Bool {
        segments.allSatisfy { $0 == 0 }
    }

    var length: Int {
        segments.reduce(0, +)
    }

    init(segments: [Int]) {
        self.segments = segments
    }

    /// Decodes `DB_Wpn.Sharp`: seven two-digit lengths, purple first and red last.
    init?(code: String) {
        let digits = Array(code)
        guard digits.count == 14 else { return nil }
        var segments: [Int] = []
        for start in stride(from: 12, through: 0, by: -2) {
            guard let value = Int(String(digits[start..<start + 2])) else { return nil }
            segments.append(value)
        }
        self.segments = segments
    }

    /// The gauge without `units` from its sharp end, as the data layer derives the lower
    /// Handicraft levels: from purple down, each color loses what's left to remove.
    func trimmed(by units: Int) -> Sharpness {
        var remaining = units
        var segments = segments
        for index in segments.indices.reversed() {
            let kept = max(0, segments[index] - remaining)
            remaining = max(0, remaining - segments[index])
            segments[index] = kept
        }
        return Sharpness(segments: segments)
    }
}

/// A weapon's detail beyond its list row: sharpness and the class-specific fields.
nonisolated struct WeaponDetail: RowDecodable, Hashable {
    let weapon: Weapon
    /// The gauge as stored: with Handicraft +2 when `handicraftExtends`, otherwise unchanged
    /// by Handicraft. `nil` for bowguns and bows, whose gauge is all zeros.
    let sharpness: Sharpness?
    /// Whether Handicraft lengthens the gauge (`SharpP1` = 1).
    let handicraftExtends: Bool

    /// Gunlance shell type and level, such as "Wide Lv2".
    let shellType: String?
    /// Switch axe or charge blade phial.
    let phial: String?
    /// Insect glaive kinsect type.
    let kinsectType: String?
    /// Hunting horn notes (`HHNote_n`), three for a horn.
    let notes: [Int]
    let reloadSpeed: String?
    let recoil: String?
    let deviation: String?
    let arcShot: String?
    /// Bow shot types for charge levels 1–4, as "Rapid Lv1"; `nil` where a level has none.
    let chargeShots: [String?]

    init(row: Row) throws(DatabaseError) {
        weapon = try Weapon(row: row)
        let sharpness = Sharpness(code: try row.string("Sharp"))
        self.sharpness = sharpness?.isEmpty == false ? sharpness : nil
        handicraftExtends = try row.int("SharpP1") == 1

        /// `---` (ID −1) is "none" in every lookup table.
        func name(_ column: String) throws(DatabaseError) -> String? {
            let value = try row.string(column)
            return value == "---" || value.isEmpty ? nil : value
        }
        shellType = try name("GLShotType_Name")
        phial = try name("AxePhial_Name")
        kinsectType = try name("ISKinsectType_Name")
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
        var chargeShots: [String?] = []
        for n in 1...4 {
            chargeShots.append(try name("BowShotType\(n)_Name"))
        }
        self.chargeShots = chargeShots
    }

    /// The gauge at Handicraft +0, +1 or +2. The data layer removes 10 and 5 units from the
    /// stored +2 gauge for +0 and +1 (`Sharp0`, `Sharp1`), and leaves it alone unless `SharpP1`
    /// is 1.
    func sharpness(handicraft level: Int) -> Sharpness? {
        guard let sharpness, handicraftExtends else { return sharpness }
        return sharpness.trimmed(by: (2 - min(max(level, 0), 2)) * 5)
    }

    /// The weapon with ID `id`, with form `t`'s lookup names, joined as its list query joins
    /// them (every lookup table has a −1 "---" row).
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> WeaponDetail? {
        func lookup(_ table: String, _ alias: String, on column: String) -> String {
            "JOIN ID_Wpn_\(table) AS \(alias) ON A.\(column) = \(alias).Wpn_\(table)_ID"
        }
        func name(_ table: String, _ alias: String, as label: String) -> String {
            "\(alias).\(language.column("Wpn_\(table)_")) AS \(label)"
        }
        let spAtk = language.column("Wpn_SpAtk_")
        return try await database.fetchFirst(WeaponDetail.self, """
            SELECT A.Wpn_ID, Wpn_Type_ID, B.\(language.column("Wpn_Name_")) AS Wpn_Name, Child, Rare, Atk,
                   SpAtk1_ID, SpAtk1_Pt, S1.\(spAtk) AS SpAtk1_Name, SpAtk2_ID, SpAtk2_Pt, S2.\(spAtk) AS SpAtk2_Name,
                   Affinity, Def, Slot, ProPx, LvUpPx, Sharp, SharpP1,
                   \(name("ShotType", "C", as: "GLShotType_Name")), \(name("AxePhial", "D", as: "AxePhial_Name")),
                   \(name("ISKinsectType", "M", as: "ISKinsectType_Name")), HHNote1_ID, HHNote2_ID, HHNote3_ID,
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
            \(lookup("ISKinsectType", "M", on: "ISKinsectType_ID"))
            \(lookup("GunReloadSpd", "E", on: "GunReloadSpd_ID"))
            \(lookup("GunRecoil", "F", on: "GunRecoil_ID"))
            \(lookup("GunSteadiness", "G", on: "GunSteadiness_ID"))
            \(lookup("BowShot", "H", on: "BowShot_ID"))
            \(lookup("ShotType", "I", on: "BowShotType1_ID"))
            \(lookup("ShotType", "J", on: "BowShotType2_ID"))
            \(lookup("ShotType", "K", on: "BowShotType3_ID"))
            \(lookup("ShotType", "L", on: "BowShotType4_ID"))
            WHERE A.Wpn_ID = ?
            """, [SQLValue(id)])
    }
}

/// The tables of a weapon's detail, as form `t`'s grids below the list: its place in the
/// upgrade tree, produce and upgrade materials, load info and melodies.
///
/// The material, ammo and melody queries match the exe's (u1704.sql lines 184, 185, 188 and
/// 191), written as JOINs.
nonisolated enum WeaponDetailSection: CaseIterable, Sendable {
    case upgradesFrom
    case upgradesTo
    case produce
    case upgrade
    /// Light bowgun ammo, with rapid fire and its wait.
    case lightBowgunAmmo
    /// Heavy bowgun ammo, with crouching fire.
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

    /// Whether a weapon of `type` has this table, as form `t` shows its grids per class.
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

    /// The section's rows for weapon `weaponID`. The upgrade tables come from `WeaponTree`.
    func rows(weaponID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        switch self {
        case .upgradesFrom, .upgradesTo:
            let ids = self == .upgradesFrom ? WeaponTree.parent(of: weaponID).map { [$0] } ?? [] : WeaponTree.upgrades[weaponID] ?? []
            return try await Weapon.find(ids, in: database, language: language).enumerated().map { index, weapon in
                DetailRow(
                    index: index,
                    values: [.icon(weapon.iconName, weapon.name), .number(weapon.rarity), .dashedNumber(weapon.attack)],
                    links: [0: Destination(module: .weapon, entryID: weapon.id)]
                )
            }
        case .produce, .upgrade:
            return try await rows(sql: """
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
                FROM DB_ItmtoWpn AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Wpn_ID = ? AND A.Type = '\(self == .produce ? "P" : "U")' ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                return ([.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty"))],
                        [0: Destination(module: .item, entryID: itemID)])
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
                return (values, [0: Destination(module: .item, entryID: itemID)])
            }
        case .melodies:
            // The exe's query has no ORDER BY; SQLite returns the rows in `ID` order.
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
                    values.append(note > 0 ? .icon("HHNote_\(note)", "") : .text(""))
                }
                return (values, [1: Destination(module: .hornMelody, entryID: songID)])
            }
        }
    }

    private func rows(sql: String, _ weaponID: Int, in database: Database, makeRow: (Row) throws(DatabaseError) -> ([DetailValue], [Int: Destination])) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows(sql, [SQLValue(weaponID)]).enumerated().map { index, row throws(DatabaseError) in
            let (values, links) = try makeRow(row)
            return DetailRow(index: index, values: values, links: links)
        }
    }
}

extension WeaponTree {
    /// The weapon that upgrades into `id`, if any.
    static func parent(of id: Int) -> Int? {
        parents[id]
    }

    private static let parents: [Int: Int] = {
        var parents: [Int: Int] = [:]
        for (parent, children) in upgrades {
            for child in children {
                parents[child] = parent
            }
        }
        return parents
    }()
}

extension Weapon {
    /// The weapons with the given IDs, in that order.
    static func find(_ ids: [Int], in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        var weapons: [Weapon] = []
        for id in ids {
            if let weapon = try await find(id, in: database, language: language) {
                weapons.append(weapon)
            }
        }
        return weapons
    }
}
