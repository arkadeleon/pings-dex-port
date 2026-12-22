//
//  WeaponDetail.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// A weapon's detail beyond its core row: sharpness and class-specific fields.
struct WeaponDetail: RowDecodable, Hashable {
    /// Maximum sharpness bar length in MHRS (400 hits = 80 units, 5 hits per unit).
    static let sharpnessMaximumLength = 80

    let weapon: Weapon
    /// The gauge as stored: at Handicraft +5 when `handicraftExtends`, otherwise unchanged
    /// by Handicraft. `nil` for bowguns and bows, whose gauge is all zeros.
    let sharpness: Sharpness?
    /// Whether Handicraft Lv1–5 lengthens the gauge (`SharpP1` = 1 for melee weapons).
    let handicraftExtends: Bool
    /// Whether Bow Charge Level 4 requires Bow Charge Plus (`SharpP1` = 1 for bows).
    let bowCharge4NeedsUnlock: Bool

    /// Gunlance shell type and level, such as `"Wide Lv2"`, and its ID (1–8 Normal, 9–16 Wide, 17–24 Long).
    let shellType: String?
    let shellTypeID: Int
    /// Switch Axe or Charge Blade phial, its `ID_Wpn_AxePhial` ID, and optional status/element points.
    let phial: String?
    let phialID: Int
    let phialPoints: Int
    /// Insect Glaive Kinsect Level (1–15).
    let kinsectLevel: Int
    /// Hunting Horn's three fixed Melody Effect IDs and localized names.
    let melodyIDs: [Int]
    let melodyNames: [String]
    let reloadSpeed: String?
    let recoil: String?
    let deviation: String?
    /// Bow arc shot and its `ID_Wpn_BowArc` ID.
    let arcShot: String?
    let arcShotID: Int
    /// Bow shot types for charge levels 1–4, such as `"Rapid Lv3"`; `nil` where a level has none.
    let chargeShots: [String?]

    /// Switch Axe / Charge Blade phial text, appending points when non-zero (e.g. `"Exhaust 15"`).
    var phialText: String? {
        guard let phial else { return nil }
        return phialPoints > 0 ? "\(phial) \(phialPoints)" : phial
    }

    init(row: Row) throws(DatabaseError) {
        let weapon = try Weapon(row: row)
        self.weapon = weapon
        let sharpness = Sharpness(code: try row.string("Sharp"))
        self.sharpness = sharpness?.isEmpty == false ? sharpness : nil
        let sharpP1 = try row.int("SharpP1") == 1
        handicraftExtends = weapon.type.isMelee && sharpP1
        bowCharge4NeedsUnlock = weapon.type == .bow && sharpP1

        func name(_ column: String) throws(DatabaseError) -> String? {
            let value = try row.string(column)
            return value == "---" || value.isEmpty ? nil : value
        }
        shellType = try name("GLShot_Name")
        shellTypeID = try row.int("GLShot_ID")
        phial = try name("AxePhial_Name")
        phialID = try row.int("AxePhial_ID")
        phialPoints = try row.int("AxePhial_Pt")
        kinsectLevel = try row.int("IGKinsectLv")

        var melodyIDs: [Int] = []
        var melodyNames: [String] = []
        for n in 1...3 {
            let id = try row.int("HHSong\(n)_ID")
            if id >= 0, let melodyName = try name("HHSong\(n)_Name") {
                melodyIDs.append(id)
                melodyNames.append(melodyName)
            }
        }
        self.melodyIDs = melodyIDs
        self.melodyNames = melodyNames

        reloadSpeed = try name("BGReload_Name")
        recoil = try name("BGRecoil_Name")
        deviation = try name("BGDeviation_Name")
        arcShot = try name("BowArc_Name")
        arcShotID = try row.int("BowArc_ID")
        var chargeShots: [String?] = []
        for n in 1...4 {
            chargeShots.append(try name("BowCharge\(n)_Name"))
        }
        self.chargeShots = chargeShots
    }

    /// The gauge at Handicraft Lv0–5. Each level adds 10 hits (2 units), so level `level` trims
    /// `(5 - level) * 2` units from the stored +5 gauge when `handicraftExtends` is true.
    func sharpness(handicraft level: Int) -> Sharpness? {
        guard let sharpness, handicraftExtends else { return sharpness }
        let clamped = min(max(level, 0), 5)
        return sharpness.trimmed(by: (5 - clamped) * 2)
    }
}

/// Queries for `WeaponDetail` rows.
enum WeaponDetailQuery {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [WeaponDetail] {
        try await database.fetch(WeaponDetail.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.Wpn_ID")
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
        let hhName = language.column("HHSong_Name_")
        return """
            SELECT A.Wpn_ID, A.Wpn_Type_ID, B.\(language.column("Wpn_Name_")) AS Wpn_Name, A.Tex, A.Child, A.Rare, A.Atk,
                   A.SpAtk1_ID, A.SpAtk1_Pt, S1.\(spAtk) AS SpAtk1_Name, A.SpAtk2_ID, A.SpAtk2_Pt, S2.\(spAtk) AS SpAtk2_Name,
                   A.Affinity, A.Def, A.Slot1, A.Slot2, A.Slot3, A.SlotR, A.ProPx, A.LvUpPx,
                   A.Sharp, A.SharpP1, A.GLShot_ID, A.AxePhial_ID, A.AxePhial_Pt, A.IGKinsectLv, A.BowArc_ID,
                   \(name("GLShot", "C", as: "GLShot_Name")),
                   \(name("AxePhial", "D", as: "AxePhial_Name")),
                   A.HHSong1_ID, H1.\(hhName) AS HHSong1_Name,
                   A.HHSong2_ID, H2.\(hhName) AS HHSong2_Name,
                   A.HHSong3_ID, H3.\(hhName) AS HHSong3_Name,
                   \(name("BGReload", "E", as: "BGReload_Name")),
                   \(name("BGRecoil", "F", as: "BGRecoil_Name")),
                   \(name("BGDeviation", "G", as: "BGDeviation_Name")),
                   \(name("BowArc", "H", as: "BowArc_Name")),
                   \(name("BowCharge", "I", as: "BowCharge1_Name")),
                   \(name("BowCharge", "J", as: "BowCharge2_Name")),
                   \(name("BowCharge", "K", as: "BowCharge3_Name")),
                   \(name("BowCharge", "L", as: "BowCharge4_Name"))
            FROM DB_Wpn AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_SpAtk AS S1 ON A.SpAtk1_ID = S1.Wpn_SpAtk_ID
            JOIN ID_Wpn_SpAtk AS S2 ON A.SpAtk2_ID = S2.Wpn_SpAtk_ID
            \(lookup("GLShot", "C", on: "GLShot_ID"))
            \(lookup("AxePhial", "D", on: "AxePhial_ID"))
            JOIN ID_Wpn_HHSong_Name AS H1 ON A.HHSong1_ID = H1.HHSong_ID
            JOIN ID_Wpn_HHSong_Name AS H2 ON A.HHSong2_ID = H2.HHSong_ID
            JOIN ID_Wpn_HHSong_Name AS H3 ON A.HHSong3_ID = H3.HHSong_ID
            \(lookup("BGReload", "E", on: "BGReload_ID"))
            \(lookup("BGRecoil", "F", on: "BGRecoil_ID"))
            \(lookup("BGDeviation", "G", on: "BGDeviation_ID"))
            \(lookup("BowArc", "H", on: "BowArc_ID"))
            \(lookup("BowCharge", "I", on: "BowCharge1_ID"))
            \(lookup("BowCharge", "J", on: "BowCharge2_ID"))
            \(lookup("BowCharge", "K", on: "BowCharge3_ID"))
            \(lookup("BowCharge", "L", on: "BowCharge4_ID"))
            """
    }
}

/// The detail tables of a weapon: upgrade tree links, crafting materials, Rampage skills,
/// Hunting Horn melodies, and bowgun/bow ammo tables.
enum WeaponDetailSection: CaseIterable, Sendable {
    case upgradesFrom
    case upgradesTo
    case produce
    case upgrade
    case rampageSkills
    case melodies
    case lightBowgunAmmo
    case heavyBowgunAmmo
    case bowCoatings

    var title: String {
        switch self {
        case .upgradesFrom: String(localized: "Upgrades From")
        case .upgradesTo: String(localized: "Upgrades To")
        case .produce: String(localized: "Produce", table: "Dex")
        case .upgrade: String(localized: "Upgrade", table: "Dex")
        case .rampageSkills: String(localized: "MHRRampageSkill", table: "Dex")
        case .melodies: String(localized: "MHRMelodyEffect", table: "Dex")
        case .lightBowgunAmmo, .heavyBowgunAmmo, .bowCoatings: String(localized: "LoadInfo", table: "Dex")
        }
    }

    var autosaveName: String {
        "WeaponDetail.\(self)"
    }

    func applies(to type: WeaponType) -> Bool {
        switch self {
        case .upgradesFrom, .upgradesTo, .produce, .upgrade, .rampageSkills: true
        case .melodies: type == .huntingHorn
        case .lightBowgunAmmo: type == .lightBowgun
        case .heavyBowgunAmmo: type == .heavyBowgun
        case .bowCoatings: type == .bow
        }
    }

    var columns: [DetailColumn] {
        let item = DetailColumn.name("Item", title: String(localized: "Item", table: "Dex"), width: 180)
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
        case .rampageSkills: [
            .name("Skill", title: String(localized: "MHRRampageSkill", table: "Dex"), width: 170),
            .name("Effect", title: String(localized: "Description"), width: 260),
        ]
        case .melodies: [
            .name("Melody", title: String(localized: "HornSong", table: "Dex"), width: 160),
            .number("Duration", title: String(localized: "Duration"), width: 64),
            .name("Effect", title: String(localized: "Description"), width: 240),
        ]
        case .lightBowgunAmmo: [
            item,
            .number("LoadQty", title: String(localized: "LoadQty", table: "Dex"), width: 64),
            DetailColumn(id: "MovingShot", title: String(localized: "Moving Shot"), width: 26, showsTitle: false),
            DetailColumn(id: "MovingReload", title: String(localized: "Moving Reload"), width: 26, showsTitle: false),
            DetailColumn(id: "AutoReload", title: String(localized: "Single-Shot Auto-Reload"), width: 26, showsTitle: false),
            DetailColumn(id: "RapidFire", title: String(localized: "RapidFire", table: "Dex"), width: 26, showsTitle: false),
        ]
        case .heavyBowgunAmmo: [
            item,
            .number("LoadQty", title: String(localized: "LoadQty", table: "Dex"), width: 64),
            DetailColumn(id: "MovingShot", title: String(localized: "Moving Shot"), width: 26, showsTitle: false),
            DetailColumn(id: "MovingReload", title: String(localized: "Moving Reload"), width: 26, showsTitle: false),
            DetailColumn(id: "AutoReload", title: String(localized: "Single-Shot Auto-Reload"), width: 26, showsTitle: false),
        ]
        case .bowCoatings: [
            item,
            .number("LoadQty", title: String(localized: "LoadQty", table: "Dex"), width: 64),
            .number("LoadQtyP", title: String(localized: "LoadQtyUnlock", table: "Dex"), width: 64),
        ]
        }
    }

    func rows(weaponID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        switch self {
        case .upgradesFrom, .upgradesTo:
            let ids = self == .upgradesFrom ? WeaponTree.parent(of: weaponID).map { [$0] } ?? [] : WeaponTree.upgrades[weaponID] ?? []
            return try await WeaponQuery.find(ids, in: database, language: language).enumerated().map { index, weapon in
                DetailRow(
                    index: index,
                    values: [.icon(weapon.iconName, weapon.name), .number(weapon.rarity), .dashedNumber(weapon.attack)],
                    links: [0 : Destination(module: .weapon, entryID: weapon.id)]
                )
            }
        case .produce, .upgrade:
            return try await queryRows(sql: """
                SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
                FROM DB_ItmtoWpn AS A
                JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Wpn_ID = ? AND A.Type = '\(self == .produce ? "P" : "U")'
                ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
                return (
                    [.icon(icon, try row.string("Itm_Name")), .number(try row.int("Qty"))],
                    [0 : Destination(module: .item, entryID: itemID)]
                )
            }
        case .rampageSkills:
            return try await queryRows(sql: """
                SELECT A.RampSkl_ID, R.Color, N.\(language.column("RampSkl_Name_")) AS RampSkl_Name,
                       D.\(language.column("RampSkl_Des_")) AS RampSkl_Des
                FROM DB_WpntoRampSkl AS A
                JOIN DB_RampSkl AS R ON A.RampSkl_ID = R.RampSkl_ID
                JOIN ID_RampSkl_Name AS N ON A.RampSkl_ID = N.RampSkl_ID
                JOIN ID_RampSkl_Des AS D ON A.RampSkl_ID = D.RampSkl_ID
                WHERE A.Wpn_ID = ?
                ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let skillID = try row.int("RampSkl_ID")
                let icon = String(format: "RampSkl_%02d", try row.int("Color"))
                return (
                    [.icon(icon, try row.string("RampSkl_Name")), .text(try row.string("RampSkl_Des"))],
                    [0 : Destination(module: .rampageSkill, entryID: skillID)]
                )
            }
        case .melodies:
            return try await queryRows(sql: """
                SELECT A.HHSong_ID, S.Duration, N.\(language.column("HHSong_Name_")) AS HHSong_Name,
                       D.\(language.column("HHSong_Des_")) AS HHSong_Des
                FROM DB_WpntoHHSong AS A
                JOIN DB_HHSong AS S ON A.HHSong_ID = S.HHSong_ID
                JOIN ID_Wpn_HHSong_Name AS N ON A.HHSong_ID = N.HHSong_ID
                JOIN ID_Wpn_HHSong_Des AS D ON A.HHSong_ID = D.HHSong_ID
                WHERE A.Wpn_ID = ?
                ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let songID = try row.int("HHSong_ID")
                let duration = try row.int("Duration")
                let durationText = duration > 0 ? "\(duration)s" : "–"
                return (
                    [.text(try row.string("HHSong_Name")), .text(durationText), .text(try row.string("HHSong_Des"))],
                    [0 : Destination(module: .hornMelody, entryID: songID)]
                )
            }
        case .lightBowgunAmmo, .heavyBowgunAmmo:
            let includesRapidFire = self == .lightBowgunAmmo
            return try await queryRows(sql: """
                SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name,
                       A.LoadQty, A.BGShot_1, A.BGShot_2, A.BGShot_3, A.BGShot_4
                FROM DB_Wpn_Ammo AS A
                JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Wpn_ID = ? AND A.LoadQty > 0
                ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
                var values: [DetailValue] = [
                    .icon(icon, try row.string("Itm_Name")),
                    .number(try row.int("LoadQty")),
                    try row.int("BGShot_1") == 1 ? .icon("WpnAmmo_1", "", accessibilityLabel: String(localized: "Moving Shot")) : .text(""),
                    try row.int("BGShot_2") == 1 ? .icon("WpnAmmo_2", "", accessibilityLabel: String(localized: "Moving Reload")) : .text(""),
                    try row.int("BGShot_3") == 1 ? .icon("WpnAmmo_3", "", accessibilityLabel: String(localized: "Single-Shot Auto-Reload")) : .text(""),
                ]
                if includesRapidFire {
                    values.append(
                        try row.int("BGShot_4") == 1 ? .icon("WpnAmmo_4", "", accessibilityLabel: String(localized: "RapidFire", table: "Dex")) : .text("")
                    )
                }
                return (values, [0 : Destination(module: .item, entryID: itemID)])
            }
        case .bowCoatings:
            return try await queryRows(sql: """
                SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name,
                       A.LoadQty, A.LoadQtyP
                FROM DB_Wpn_Ammo AS A
                JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Wpn_ID = ? AND (A.LoadQty > 0 OR A.LoadQtyP > 0)
                ORDER BY A.ID
                """, weaponID, in: database) { row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
                return (
                    [
                        .icon(icon, try row.string("Itm_Name")),
                        .dashedNumber(try row.int("LoadQty")),
                        .dashedNumber(try row.int("LoadQtyP")),
                    ],
                    [0 : Destination(module: .item, entryID: itemID)]
                )
            }
        }
    }

    private func queryRows(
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
