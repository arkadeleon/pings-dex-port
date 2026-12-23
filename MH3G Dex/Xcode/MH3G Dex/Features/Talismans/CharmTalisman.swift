//
//  CharmTalisman.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A single MH3G talisman entry from `DB_Tls` joined with its charm table row in `DB_Rnd`.
struct CharmTalisman: RowDecodable, Hashable, Sendable {
    let id: Int
    /// Charm table `1…17` (`DB_Rnd.Rnd_Table`).
    let table: Int
    /// Display order within the charm table (`DB_Rnd.Rnd_ID_Display`, `0…5399`).
    let randomOrder: Int
    /// Underlying PRNG seed (`DB_Tls.Rnd_Seed`).
    let seed: Int
    /// Appraisal charm item ID (`39` Mystery, `40` Shining, `41` Timeworn, `42` Enduring).
    let charmID: Int
    let charmName: String
    /// Talisman tier (`ID_Tls_Lv` `1…10`, Pawn through Creator).
    let levelID: Int
    let levelName: String
    let skill1ID: Int
    let skill1Name: String
    let skill1Points: Int
    /// `-1` when the talisman has only one skill.
    let skill2ID: Int
    let skill2Name: String
    /// `nil` when `skill2ID == -1`.
    let skill2Points: Int?
    /// `0…3`.
    let slots: Int

    var tableText: String {
        "T\(table)"
    }

    var charmIconName: String {
        String(format: "Itm_%04d", charmID)
    }

    var skill1Text: String {
        "\(skill1Name) \(TalismanFormatting.signed(skill1Points))"
    }

    var skill2Text: String {
        guard skill2ID > 0, let skill2Points else { return "–" }
        return "\(skill2Name) \(TalismanFormatting.signed(skill2Points))"
    }

    var slotsText: String {
        TalismanFormatting.slots(slots)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Tls_ID")
        table = try row.int("Rnd_Table")
        randomOrder = try row.int("Rnd_ID_Display")
        seed = try row.int("Rnd_Seed")
        charmID = try row.int("Itm_ID")
        charmName = try row.string("Charm_Name")
        levelID = try row.int("Tls_Lv_ID")
        levelName = try row.string("Tls_Lv")
        skill1ID = try row.int("SklTree1_ID")
        skill1Name = try row.string("Skl1_Name")
        skill1Points = try row.int("SklTree1_Pt")
        skill2ID = try row.int("SklTree2_ID")
        skill2Name = try row.string("Skl2_Name")
        skill2Points = try row.optionalInt("SklTree2_Pt")
        slots = try row.int("Slot")
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(levelName)
            || search(charmName)
            || search(skill1Name)
            || (skill2ID > 0 && search(skill2Name))
            || search(String(randomOrder))
            || search(String(seed))
    }
}

enum TalismanFormatting {
    static func signed(_ points: Int) -> String {
        points > 0 ? "+\(points)" : String(points)
    }

    static func slots(_ count: Int) -> String {
        String(repeating: "O", count: count) + String(repeating: "-", count: 3 - count)
    }
}

/// Filter parameters translated into SQL `WHERE` clauses for `DB_Tls` + `DB_Rnd`.
struct TalismanSearchCriteria: Equatable, Sendable {
    var table: Int?
    var charmID: Int?
    var levelID: Int?
    var skillAID: Int?
    var skillBID: Int?
    var skillAPoints: RangeFilter.Snapshot
    var skillBPoints: RangeFilter.Snapshot
    var slots: RangeFilter.Snapshot
    var searchText: String
}

/// A capped SQL search result along with the exact matching count across all 261,448 talismans.
struct TalismanSearchResult: Sendable {
    let rows: [CharmTalisman]
    let totalCount: Int
}

/// Localized options for the Talisman search filter popover.
struct TalismanFilterOptions: Sendable {
    let tables: [FilterGroup.Option]
    let charms: [FilterGroup.Option]
    let levels: [FilterGroup.Option]
    let skills: [FilterGroup.Option]
}

/// SQL queries for `DB_Tls` (261,448 rows) and `DB_Rnd` (65,362 rows).
enum TalismanQueries {
    static let resultLimit = 2000
    /// Appraisal charm item IDs in `DB_Tls.Itm_ID` (Mystery, Shining, Timeworn, Enduring).
    static let charmIDs = [39, 40, 41, 42]

    static func filterOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> TalismanFilterOptions {
        let tables = (1...17).map { table in
            FilterGroup.Option(value: table, title: RandomTableQueries.tableTitle(table))
        }
        let charms = try await database.rows("""
            SELECT Itm_ID AS ID, \(language.column("Itm_Name_")) AS Name
            FROM ID_Itm_Name
            WHERE Itm_ID IN (39, 40, 41, 42)
            ORDER BY Itm_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
        let levels = try await database.rows("""
            SELECT Tls_Lv_ID AS ID, \(language.column("Tls_Lv_")) AS Name
            FROM ID_Tls_Lv
            WHERE Tls_Lv_ID > 0
            ORDER BY Tls_Lv_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
        let skills = try await database.rows("""
            SELECT SklTree_ID AS ID, \(language.column("SklTree_Name_")) AS Name
            FROM ID_SklTree_Name
            WHERE SklTree_ID > 1
            ORDER BY SklTree_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
        return TalismanFilterOptions(tables: tables, charms: charms, levels: levels, skills: skills)
    }

    static func search(
        _ criteria: TalismanSearchCriteria,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> TalismanSearchResult {
        var clauses: [String] = []
        var arguments: [SQLValue] = []

        if let table = criteria.table {
            clauses.append("R.Rnd_Table = ?")
            arguments.append(SQLValue(table))
        }
        if let charmID = criteria.charmID {
            clauses.append("A.Itm_ID = ?")
            arguments.append(SQLValue(charmID))
        }
        if let levelID = criteria.levelID {
            clauses.append("A.Tls_Lv_ID = ?")
            arguments.append(SQLValue(levelID))
        }
        if let minSlots = criteria.slots.minValue {
            clauses.append("A.Slot >= ?")
            arguments.append(SQLValue(minSlots))
        }
        if let maxSlots = criteria.slots.maxValue {
            clauses.append("A.Slot <= ?")
            arguments.append(SQLValue(maxSlots))
        }

        appendSkillClauses(criteria, clauses: &clauses, arguments: &arguments)

        let query = criteria.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let needsNameJoinsForCount = !query.isEmpty
        if !query.isEmpty {
            let pattern = "%\(query)%"
            var searchParts = [
                "S1.\(language.column("SklTree_Name_")) LIKE ?",
                "S2.\(language.column("SklTree_Name_")) LIKE ?",
                "L.\(language.column("Tls_Lv_")) LIKE ?",
                "I.\(language.column("Itm_Name_")) LIKE ?",
            ]
            for _ in 0..<4 {
                arguments.append(SQLValue(stringLiteral: pattern))
            }
            if let number = Int(query) {
                searchParts.append("R.Rnd_ID_Display = ?")
                searchParts.append("A.Rnd_Seed = ?")
                arguments.append(SQLValue(number))
                arguments.append(SQLValue(number))
            } else if query.uppercased().hasPrefix("T"), let tableNumber = Int(query.dropFirst()), (1...17).contains(tableNumber) {
                searchParts.append("R.Rnd_Table = ?")
                arguments.append(SQLValue(tableNumber))
            }
            clauses.append("(\(searchParts.joined(separator: " OR ")))")
        }

        let whereSQL = clauses.isEmpty ? "" : "WHERE " + clauses.joined(separator: " AND ")

        let countSQL: String
        if needsNameJoinsForCount {
            countSQL = """
                SELECT COUNT(*) AS Total
                \(fromClause)
                \(whereSQL)
                """
        } else if clauses.isEmpty {
            countSQL = "SELECT COUNT(*) AS Total FROM DB_Tls"
        } else {
            countSQL = """
                SELECT COUNT(*) AS Total
                FROM DB_Tls AS A
                JOIN DB_Rnd AS R ON A.Rnd_Seed = R.Rnd_Seed
                \(whereSQL)
                """
        }

        let totalCount: Int
        if let row = try await database.rows(countSQL, arguments).first {
            totalCount = try row.int("Total")
        } else {
            totalCount = 0
        }

        let orderSQL = clauses.isEmpty ? "ORDER BY A.Tls_ID" : "ORDER BY R.Rnd_Table, R.Rnd_ID_Display, A.Itm_ID"
        let selectSQL = """
            \(selectColumns(language))
            \(fromClause)
            \(whereSQL)
            \(orderSQL)
            LIMIT \(resultLimit)
            """
        let rows = try await database.fetch(CharmTalisman.self, selectSQL, arguments)
        return TalismanSearchResult(rows: rows, totalCount: totalCount)
    }

    static func selectColumns(_ language: GameLanguage) -> String {
        let skillName = language.column("SklTree_Name_")
        return """
            SELECT A.Tls_ID, R.Rnd_Table, R.Rnd_ID_Display, A.Rnd_Seed,
                   A.Itm_ID, I.\(language.column("Itm_Name_")) AS Charm_Name,
                   A.Tls_Lv_ID, L.\(language.column("Tls_Lv_")) AS Tls_Lv,
                   A.SklTree1_ID, S1.\(skillName) AS Skl1_Name, A.SklTree1_Pt,
                   A.SklTree2_ID, S2.\(skillName) AS Skl2_Name, A.SklTree2_Pt, A.Slot
            """
    }

    static let fromClause = """
        FROM DB_Tls AS A
        JOIN DB_Rnd AS R ON A.Rnd_Seed = R.Rnd_Seed
        JOIN ID_Itm_Name AS I ON A.Itm_ID = I.Itm_ID
        JOIN ID_Tls_Lv AS L ON A.Tls_Lv_ID = L.Tls_Lv_ID
        JOIN ID_SklTree_Name AS S1 ON A.SklTree1_ID = S1.SklTree_ID
        JOIN ID_SklTree_Name AS S2 ON A.SklTree2_ID = S2.SklTree_ID
        """

    private static func appendSkillClauses(
        _ criteria: TalismanSearchCriteria,
        clauses: inout [String],
        arguments: inout [SQLValue]
    ) {
        func slotMatch(idColumn: String, ptColumn: String, skillID: Int, points: RangeFilter.Snapshot, args: inout [SQLValue]) -> String {
            var parts = ["\(idColumn) = ?"]
            args.append(SQLValue(skillID))
            if let minValue = points.minValue {
                parts.append("\(ptColumn) >= ?")
                args.append(SQLValue(minValue))
            }
            if let maxValue = points.maxValue {
                parts.append("\(ptColumn) <= ?")
                args.append(SQLValue(maxValue))
            }
            return "(\(parts.joined(separator: " AND ")))"
        }

        switch (criteria.skillAID, criteria.skillBID) {
        case let (skillA?, skillB?):
            let ab1 = slotMatch(idColumn: "A.SklTree1_ID", ptColumn: "A.SklTree1_Pt", skillID: skillA, points: criteria.skillAPoints, args: &arguments)
            let ab2 = slotMatch(idColumn: "A.SklTree2_ID", ptColumn: "A.SklTree2_Pt", skillID: skillB, points: criteria.skillBPoints, args: &arguments)
            let ba1 = slotMatch(idColumn: "A.SklTree1_ID", ptColumn: "A.SklTree1_Pt", skillID: skillB, points: criteria.skillBPoints, args: &arguments)
            let ba2 = slotMatch(idColumn: "A.SklTree2_ID", ptColumn: "A.SklTree2_Pt", skillID: skillA, points: criteria.skillAPoints, args: &arguments)
            clauses.append("((\(ab1) AND \(ab2)) OR (\(ba1) AND \(ba2)))")
        case let (skillA?, nil):
            let s1 = slotMatch(idColumn: "A.SklTree1_ID", ptColumn: "A.SklTree1_Pt", skillID: skillA, points: criteria.skillAPoints, args: &arguments)
            let s2 = slotMatch(idColumn: "A.SklTree2_ID", ptColumn: "A.SklTree2_Pt", skillID: skillA, points: criteria.skillAPoints, args: &arguments)
            clauses.append("(\(s1) OR \(s2))")
        case let (nil, skillB?):
            let s1 = slotMatch(idColumn: "A.SklTree1_ID", ptColumn: "A.SklTree1_Pt", skillID: skillB, points: criteria.skillBPoints, args: &arguments)
            let s2 = slotMatch(idColumn: "A.SklTree2_ID", ptColumn: "A.SklTree2_Pt", skillID: skillB, points: criteria.skillBPoints, args: &arguments)
            clauses.append("(\(s1) OR \(s2))")
        case (nil, nil):
            if let minValue = criteria.skillAPoints.minValue {
                clauses.append("A.SklTree1_Pt >= ?")
                arguments.append(SQLValue(minValue))
            }
            if let maxValue = criteria.skillAPoints.maxValue {
                clauses.append("A.SklTree1_Pt <= ?")
                arguments.append(SQLValue(maxValue))
            }
            if let minValue = criteria.skillBPoints.minValue {
                clauses.append("A.SklTree2_Pt >= ?")
                arguments.append(SQLValue(minValue))
            }
            if let maxValue = criteria.skillBPoints.maxValue {
                clauses.append("A.SklTree2_Pt <= ?")
                arguments.append(SQLValue(maxValue))
            }
        }
    }
}

/// Filter groups and numeric ranges for searching `DB_Tls`.
@MainActor
final class TalismanFilters {
    let table = FilterGroup(title: String(localized: "RandomTable", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let charm = FilterGroup(title: String(localized: "Charm", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let level = FilterGroup(title: String(localized: "Talisman", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let skillA = FilterGroup(title: String(localized: "SkillTreeA", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let skillB = FilterGroup(title: String(localized: "SkillTreeB", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    let skillAPoints = RangeFilter(title: "\(String(localized: "SkillTreeA", table: "Dex")) \(String(localized: "Point", table: "Dex"))", bounds: -10...13)
    let skillBPoints = RangeFilter(title: "\(String(localized: "SkillTreeB", table: "Dex")) \(String(localized: "Point", table: "Dex"))", bounds: -10...13)
    let slots = RangeFilter(title: String(localized: "Slot", table: "Dex"), bounds: 0...3)

    var groups: [FilterGroup] {
        [table, charm, level, skillA, skillB]
    }

    var ranges: [RangeFilter] {
        [skillAPoints, skillBPoints, slots]
    }

    func setOptions(_ options: TalismanFilterOptions) {
        table.options = options.tables
        charm.options = options.charms
        level.options = options.levels
        skillA.options = options.skills
        skillB.options = options.skills
    }

    func criteria(searchText: String) -> TalismanSearchCriteria {
        TalismanSearchCriteria(
            table: table.selection.first,
            charmID: charm.selection.first,
            levelID: level.selection.first,
            skillAID: skillA.selection.first,
            skillBID: skillB.selection.first,
            skillAPoints: skillAPoints.snapshot,
            skillBPoints: skillBPoints.snapshot,
            slots: slots.snapshot,
            searchText: searchText
        )
    }
}
