//
//  Monster.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A monster from `ID_Mon_Name`.
nonisolated struct Monster: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String

    /// The Windows app lists monsters up to this ID; higher IDs are placeholders.
    static let maximumListedID = 129

    /// The 20 × 20 list icon.
    var iconName: String {
        String(format: "Mon_S_%03d", id)
    }

    /// The 72 × 72 detail icon.
    var largeIconName: String {
        String(format: "Mon_B_%03d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Mon_ID")
        name = try row.string("Mon_Name")
    }

    /// Mirrors the Windows app's monster list query (form `w`).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Monster] {
        try await database.query(
            select(language) + " WHERE Mon_ID BETWEEN 1 AND ? ORDER BY Mon_ID",
            [SQLValue(maximumListedID)]
        )
    }

    static func find(_ id: Monster.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Monster? {
        try await database.queryFirst(select(language) + " WHERE Mon_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Mon_ID, \(language.column(prefix: "Mon_Name_")) AS Mon_Name FROM ID_Mon_Name"
    }
}

/// One row of a monster's hitzone table (`DB_Mon_Weak`): damage taken by one part, in percent.
nonisolated struct MonsterHitzone: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// The part's number on the hitzone map.
    let number: Int
    let part: String
    /// A condition such as "Enraged", or `nil`.
    let condition: String?
    let cut: Int
    let impact: Int
    let shot: Int
    let fire: Int
    let water: Int
    let thunder: Int
    let ice: Int
    let dragon: Int
    /// Stun (KO) damage.
    let stun: Int

    init(row: Row) throws(DatabaseError) {
        id = try row.int("MonPart_ID")
        number = try row.int("MonPart_Num")
        part = try row.string("MonPart_Name")
        let condition = try row.optionalString("MonPartCond_Name")
        self.condition = condition?.isEmpty == false && condition != "---" ? condition : nil
        cut = try row.int("Cut")
        impact = try row.int("Impact")
        shot = try row.int("Shot")
        fire = try row.int("Fir")
        water = try row.int("Wtr")
        thunder = try row.int("Thd")
        ice = try row.int("Ice")
        dragon = try row.int("Drg")
        stun = try row.int("Diz")
    }

    static func all(for monsterID: Monster.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MonsterHitzone] {
        try await database.query("""
            SELECT A.MonPart_ID, MonPart_Num, B.\(language.column(prefix: "Mon_Part_")) AS MonPart_Name,
                   C.\(language.column(prefix: "Mon_PartCond_")) AS MonPartCond_Name,
                   Cut, Impact, Shot, Fir, Wtr, Thd, Ice, Drg, Diz
            FROM DB_Mon_Weak AS A
            JOIN ID_Mon_Part AS B ON A.MonPart_ID = B.Mon_Part_ID
            LEFT JOIN ID_Mon_PartCond AS C ON A.MonPart_ID = C.Mon_Part_ID
            WHERE A.Mon_ID = ? ORDER BY A.MonPart_ID
            """, [SQLValue(monsterID)])
    }
}

/// How a monster resists one status (`DB_Mon_Ail`). `nil` values are blank in the data (−1).
nonisolated struct MonsterAilment: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// The status icon number (`Stat_nn`): 6 poison, 7 paralysis, 8 sleep, 9 blast, 10 stun, 11 exhaust, 13 other.
    let statID: Int
    let initialTolerance: Int?
    let toleranceIncrease: Int?
    let maximumTolerance: Int?
    /// Seconds.
    let duration: Double?
    let damage: Int?

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        statID = try row.int("Stat_ID")
        initialTolerance = Self.blankIfNegative(try row.int("TolInitial"))
        toleranceIncrease = Self.blankIfNegative(try row.int("TolIncrease"))
        maximumTolerance = Self.blankIfNegative(try row.int("TolMax"))
        let duration = try row.double("Duration")
        self.duration = duration < 0 ? nil : duration
        damage = Self.blankIfNegative(try row.int("Damage"))
    }

    /// The Windows app hides status 12, so this does too.
    static func all(for monsterID: Monster.ID, in database: Database) async throws(DatabaseError) -> [MonsterAilment] {
        try await database.query("""
            SELECT ID, Stat_ID, TolInitial, TolIncrease, TolMax, Duration, Damage
            FROM DB_Mon_Ail WHERE Mon_ID = ? AND Stat_ID <> 12 ORDER BY ID
            """, [SQLValue(monsterID)])
    }

    private static func blankIfNegative(_ value: Int) -> Int? {
        value < 0 ? nil : value
    }
}

/// How a monster reacts to one trap or bomb (`DB_Mon_Trap`). Durations are seconds; `nil` is blank.
nonisolated struct MonsterTrap: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// The trap icon number (`Trap_n`, 1–5).
    let trapID: Int
    let isEffective: Bool
    let duration: Double?
    let durationEnraged: Double?
    let durationFatigued: Double?

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        trapID = try row.int("Trap_ID")
        let isEffective = try row.int("IsEffect") > 0
        self.isEffective = isEffective
        duration = Self.seconds(try row.double("Duration"), isEffective: isEffective)
        durationEnraged = Self.seconds(try row.double("DurationEnraged"), isEffective: isEffective)
        durationFatigued = Self.seconds(try row.double("DurationFatigued"), isEffective: isEffective)
    }

    /// Ineffective traps sometimes store 0 instead of −1; neither is a real duration.
    private static func seconds(_ value: Double, isEffective: Bool) -> Double? {
        isEffective && value >= 0 ? value : nil
    }

    static func all(for monsterID: Monster.ID, in database: Database) async throws(DatabaseError) -> [MonsterTrap] {
        try await database.query("""
            SELECT ID, Trap_ID, IsEffect, Duration, DurationEnraged, DurationFatigued
            FROM DB_Mon_Trap WHERE Mon_ID = ? ORDER BY ID
            """, [SQLValue(monsterID)])
    }
}
