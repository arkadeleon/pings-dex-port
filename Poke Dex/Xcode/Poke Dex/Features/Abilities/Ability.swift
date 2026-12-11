//
//  Ability.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Which ability slot a Pokémon holds a given ability in (`DB_PM_Basic`).
enum AbilitySlot: Int, CaseIterable, Hashable, Sendable {
    case slot1 = 1
    case slot2 = 2
    case hidden = 3
}

/// One ability row from `DB_AB_Basic` joined with localized name, metadata tags, and description.
struct Ability: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let generation: Int
    let triggerID: Int
    let triggerName: String
    let targetID: Int
    let targetName: String
    let effectOnID: Int
    let effectOnName: String
    let description: String

    var generationTitle: String {
        Bundle.main.localizedString(forKey: "Gen\(generation)", value: nil, table: "Dex")
    }

    private static func selectSQL(language: GameLanguage, whereClause: String) -> String {
        let l = language.rawValue
        return """
        SELECT
            a.AB_ID,
            a.Gen_ID,
            a.AB_Trigger_ID,
            a.AB_Target_ID,
            a.AB_EffectOn_ID,
            COALESCE(NULLIF(n.AB_Name_\(l), ''), n.AB_Name_0) AS AB_Name,
            COALESCE(NULLIF(tr.AB_Trigger_\(l), ''), tr.AB_Trigger_0) AS Trigger_Name,
            COALESCE(NULLIF(tg.AB_Target_\(l), ''), tg.AB_Target_0) AS Target_Name,
            COALESCE(NULLIF(ef.AB_EffectOn_\(l), ''), ef.AB_EffectOn_0) AS EffectOn_Name,
            COALESCE(NULLIF(NULLIF(d.AB_Des_\(l), ''), '---'), d.AB_Des_0) AS AB_Des
        FROM DB_AB_Basic AS a
        JOIN ID_AB_Name AS n ON a.AB_ID = n.AB_ID
        JOIN ID_AB_Trigger AS tr ON a.AB_Trigger_ID = tr.AB_Trigger_ID
        JOIN ID_AB_Target AS tg ON a.AB_Target_ID = tg.AB_Target_ID
        JOIN ID_AB_EffectOn AS ef ON a.AB_EffectOn_ID = ef.AB_EffectOn_ID
        JOIN ID_AB_Des AS d ON a.AB_ID = d.AB_ID
        WHERE \(whereClause)
        ORDER BY a.AB_ID
        """
    }

    private static func decode(_ row: Row) throws(DatabaseError) -> Ability {
        let rawDesc = try row.string("AB_Des").trimmingCharacters(in: .whitespacesAndNewlines)
        return Ability(
            id: try row.int("AB_ID"),
            name: try row.string("AB_Name"),
            generation: try row.int("Gen_ID"),
            triggerID: try row.int("AB_Trigger_ID"),
            triggerName: try row.string("Trigger_Name"),
            targetID: try row.int("AB_Target_ID"),
            targetName: try row.string("Target_Name"),
            effectOnID: try row.int("AB_EffectOn_ID"),
            effectOnName: try row.string("EffectOn_Name"),
            description: rawDesc == "---" ? "" : rawDesc
        )
    }

    /// Loads all 233 valid abilities (`AB_ID <> -1`) in `language`, falling back to English when a cell is empty.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Ability] {
        let rows = try await database.rows(selectSQL(language: language, whereClause: "a.AB_ID <> -1"))
        var result: [Ability] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            result.append(try decode(row))
        }
        return result
    }

    /// Loads a single ability by `id` in `language`.
    static func load(id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Ability? {
        guard id > 0 else { return nil }
        let rows = try await database.rows(
            selectSQL(language: language, whereClause: "a.AB_ID = ?"),
            [.integer(Int64(id))]
        )
        guard let row = rows.first else { return nil }
        return try decode(row)
    }
}

/// One Pokémon form that has a specific ability in Slot 1, Slot 2, or Hidden slot (`DB_PM_Basic`).
struct AbilityBearer: Identifiable, Hashable, Sendable {
    var id: Int { pokemonID }

    let pokemonID: Int
    let nationalDexNumber: Int
    let name: String
    let forme: String
    let type1: PokeType
    let type2: PokeType?
    let type1Name: String
    let type2Name: String?
    let slot: AbilitySlot

    var displayName: String {
        forme.isEmpty ? name : "\(name) (\(forme))"
    }

    var iconName: String {
        String(format: "PM_Small_%04d", pokemonID)
    }

    /// Loads all Pokémon forms that have `abilityID` in Slot 1, Slot 2, or Hidden slot.
    static func load(
        abilityID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [AbilityBearer] {
        guard abilityID > 0 else { return [] }
        let l = language.rawValue
        let sql = """
        SELECT
            b.PM_ID,
            b.PM_ID_Dex1,
            b.PM_Forme_ID,
            b.Type1_ID,
            b.Type2_ID,
            b.Ability1_ID,
            b.Ability2_ID,
            b.AbilityH_ID,
            COALESCE(NULLIF(n.PM_Name_\(l), ''), n.PM_Name_0) AS PM_Name,
            COALESCE(NULLIF(f.PM_Forme_\(l), ''), f.PM_Forme_0) AS PM_Forme,
            COALESCE(NULLIF(t1.ID_Type_\(l), ''), t1.ID_Type_0) AS Type1_Name,
            COALESCE(NULLIF(t2.ID_Type_\(l), ''), t2.ID_Type_0) AS Type2_Name
        FROM DB_PM_Basic AS b
        JOIN ID_PM_Name AS n ON b.PM_ID_Dex1 = n.PM_ID_Dex1
        JOIN ID_PM_Forme AS f ON b.PM_Forme_ID = f.PM_Forme_ID
        JOIN ID_ID_Type AS t1 ON b.Type1_ID = t1.ID_Type_ID
        JOIN ID_ID_Type AS t2 ON b.Type2_ID = t2.ID_Type_ID
        WHERE b.Ability1_ID = ? OR b.Ability2_ID = ? OR b.AbilityH_ID = ?
        ORDER BY b.PM_ID_Dex1, b.PM_ID
        """

        let idValue = Int64(abilityID)
        let rows = try await database.rows(sql, [.integer(idValue), .integer(idValue), .integer(idValue)])
        var bearers: [AbilityBearer] = []
        bearers.reserveCapacity(rows.count)
        for row in rows {
            guard let type1 = PokeType(rawValue: try row.int("Type1_ID")) else { continue }
            let type2ID = try row.int("Type2_ID")
            let type2 = type2ID > 0 ? PokeType(rawValue: type2ID) : nil
            let formeID = try row.int("PM_Forme_ID")

            let slot: AbilitySlot
            if try row.int("Ability1_ID") == abilityID {
                slot = .slot1
            } else if try row.int("Ability2_ID") == abilityID {
                slot = .slot2
            } else {
                slot = .hidden
            }

            bearers.append(AbilityBearer(
                pokemonID: try row.int("PM_ID"),
                nationalDexNumber: try row.int("PM_ID_Dex1"),
                name: try row.string("PM_Name"),
                forme: formeID > 0 ? try row.string("PM_Forme") : "",
                type1: type1,
                type2: type2,
                type1Name: try row.string("Type1_Name"),
                type2Name: type2 != nil ? try row.string("Type2_Name") : nil,
                slot: slot
            ))
        }
        return bearers
    }
}
