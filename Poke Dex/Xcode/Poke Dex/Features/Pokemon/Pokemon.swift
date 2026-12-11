//
//  Pokemon.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// High-level form category matching `Form_Dex_PM`'s Single / Multi / Mega / Alola filters.
enum PokemonFormeCategory: Int, CaseIterable, Hashable, Codable, Sendable {
    case single = 0
    case multi
    case mega
    case alola

    var title: String {
        switch self {
        case .single: String(localized: "Single", table: "Dex")
        case .multi: String(localized: "Multi", table: "Dex")
        case .mega: String(localized: "Mega", table: "Dex")
        case .alola: String(localized: "Alora", table: "Dex")
        }
    }

    init(formeID: Int) {
        switch formeID {
        case -1: self = .single
        case 96, 97, 98: self = .mega
        case 186: self = .alola
        default: self = .multi
        }
    }
}

/// One Pokémon form row for the Pokémon list (`DB_PM_Basic` joined with localized lookup tables).
struct Pokemon: Identifiable, Hashable, Sendable {
    let id: Int
    let nationalDexNumber: Int
    let name: String
    let formeID: Int
    let forme: String
    let species: String
    let type1: PokeType
    let type2: PokeType?
    let type1Name: String
    let type2Name: String?
    let ability1ID: Int
    let ability2ID: Int?
    let abilityHID: Int?
    let ability1: String
    let ability2: String?
    let abilityH: String?
    let eggGroup1ID: Int
    let eggGroup2ID: Int?
    let eggGroup1: String
    let eggGroup2: String?
    let colorID: Int
    let color: String
    let shapeID: Int
    let genderRatioID: Int
    let genderRatio: String
    let evoStageID: Int
    let evoStageMax: Int
    let evoStage: String
    let baseStats: BaseStats
    let evTotal: Int

    var displayName: String {
        forme.isEmpty ? name : "\(name) (\(forme))"
    }

    var iconName: String {
        String(format: "PM_Small_%04d", id)
    }

    var formeCategory: PokemonFormeCategory {
        PokemonFormeCategory(formeID: formeID)
    }

    var generation: Int {
        switch nationalDexNumber {
        case 1...151: 1
        case 152...251: 2
        case 252...386: 3
        case 387...493: 4
        case 494...649: 5
        case 650...721: 6
        default: 7
        }
    }

    var generationTitle: String {
        Bundle.main.localizedString(forKey: "Gen\(generation)", value: nil, table: "Dex")
    }

    var isEvolvable: Bool {
        evoStageMax != 1 && evoStageID != evoStageMax
    }

    var typesSummary: String {
        if let type2Name, !type2Name.isEmpty {
            return "\(type1Name) / \(type2Name)"
        }
        return type1Name
    }

    var abilitiesSummary: String {
        [ability1, ability2, abilityH]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " / ")
    }

    var eggGroupsSummary: String {
        [eggGroup1, eggGroup2]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " / ")
    }

    /// Loads all 1,051 Pokémon forms in `language` (falling back to English when a localized cell is empty).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Pokemon] {
        let l = language.rawValue
        let sql = """
        SELECT
            a.PM_ID,
            a.PM_ID_Dex1,
            a.PM_Forme_ID,
            a.Type1_ID,
            a.Type2_ID,
            a.Ability1_ID,
            a.Ability2_ID,
            a.AbilityH_ID,
            a.PM_EggGroup1_ID,
            a.PM_EggGroup2_ID,
            a.PM_Color_ID,
            a.PM_Shape_ID,
            a.PM_GenderRatio_ID,
            a.BS_HP, a.BS_ATK, a.BS_DEF, a.BS_SPATK, a.BS_SPDEF, a.BS_SPD,
            a.EV_TTL,
            COALESCE(NULLIF(n.PM_Name_\(l), ''), n.PM_Name_0) AS PM_Name,
            COALESCE(NULLIF(f.PM_Forme_\(l), ''), f.PM_Forme_0) AS PM_Forme,
            COALESCE(NULLIF(sp.PM_Species_\(l), ''), sp.PM_Species_0) AS PM_Species,
            COALESCE(NULLIF(t1.ID_Type_\(l), ''), t1.ID_Type_0) AS Type1_Name,
            COALESCE(NULLIF(t2.ID_Type_\(l), ''), t2.ID_Type_0) AS Type2_Name,
            COALESCE(NULLIF(ab1.AB_Name_\(l), ''), ab1.AB_Name_0) AS Ability1_Name,
            COALESCE(NULLIF(ab2.AB_Name_\(l), ''), ab2.AB_Name_0) AS Ability2_Name,
            COALESCE(NULLIF(abh.AB_Name_\(l), ''), abh.AB_Name_0) AS AbilityH_Name,
            COALESCE(NULLIF(eg1.PM_EggGroup_\(l), ''), eg1.PM_EggGroup_0) AS EggGroup1_Name,
            COALESCE(NULLIF(eg2.PM_EggGroup_\(l), ''), eg2.PM_EggGroup_0) AS EggGroup2_Name,
            COALESCE(NULLIF(c.ID_Color_\(l), ''), c.ID_Color_0) AS Color_Name,
            COALESCE(NULLIF(g.PM_GenderRatio_\(l), ''), g.PM_GenderRatio_0) AS GenderRatio_Name,
            e.PM_EvoStage_ID,
            e.PM_EvoStage_Max,
            COALESCE(NULLIF(es.PM_EvoStage_\(l), ''), es.PM_EvoStage_0) AS EvoStage_Name
        FROM DB_PM_Basic AS a
        JOIN ID_PM_Name AS n ON a.PM_ID_Dex1 = n.PM_ID_Dex1
        JOIN ID_PM_Forme AS f ON a.PM_Forme_ID = f.PM_Forme_ID
        JOIN ID_PM_Species AS sp ON a.PM_Species_ID = sp.PM_Species_ID
        JOIN ID_ID_Type AS t1 ON a.Type1_ID = t1.ID_Type_ID
        JOIN ID_ID_Type AS t2 ON a.Type2_ID = t2.ID_Type_ID
        JOIN ID_AB_Name AS ab1 ON a.Ability1_ID = ab1.AB_ID
        JOIN ID_AB_Name AS ab2 ON a.Ability2_ID = ab2.AB_ID
        JOIN ID_AB_Name AS abh ON a.AbilityH_ID = abh.AB_ID
        JOIN ID_PM_EggGroup AS eg1 ON a.PM_EggGroup1_ID = eg1.PM_EggGroup_ID
        JOIN ID_PM_EggGroup AS eg2 ON a.PM_EggGroup2_ID = eg2.PM_EggGroup_ID
        JOIN ID_ID_Color AS c ON a.PM_Color_ID = c.ID_Color_ID
        JOIN ID_PM_GenderRatio AS g ON a.PM_GenderRatio_ID = g.PM_GenderRatio_ID
        JOIN DB_PM_Evo AS e ON a.PM_ID = e.PM_ID
        JOIN ID_PM_EvoStage AS es ON e.PM_EvoStage_ID = es.PM_EvoStage_ID
        ORDER BY a.PM_ID_Dex1, a.PM_ID
        """

        let rows = try await database.rows(sql)
        var result: [Pokemon] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            let formeID = try row.int("PM_Forme_ID")
            let type1ID = try row.int("Type1_ID")
            let type2ID = try row.int("Type2_ID")
            let ability1ID = try row.int("Ability1_ID")
            let ability2ID = try row.int("Ability2_ID")
            let abilityHID = try row.int("AbilityH_ID")
            let eggGroup1ID = try row.int("PM_EggGroup1_ID")
            let eggGroup2ID = try row.int("PM_EggGroup2_ID")

            guard let type1 = PokeType(rawValue: type1ID) else { continue }
            let type2 = type2ID > 0 ? PokeType(rawValue: type2ID) : nil

            let pokemon = Pokemon(
                id: try row.int("PM_ID"),
                nationalDexNumber: try row.int("PM_ID_Dex1"),
                name: try row.string("PM_Name"),
                formeID: formeID,
                forme: formeID > 0 ? try row.string("PM_Forme") : "",
                species: try row.string("PM_Species"),
                type1: type1,
                type2: type2,
                type1Name: try row.string("Type1_Name"),
                type2Name: type2 != nil ? try row.string("Type2_Name") : nil,
                ability1ID: ability1ID,
                ability2ID: ability2ID > 0 ? ability2ID : nil,
                abilityHID: abilityHID > 0 ? abilityHID : nil,
                ability1: ability1ID > 0 ? try row.string("Ability1_Name") : "",
                ability2: ability2ID > 0 ? try row.string("Ability2_Name") : nil,
                abilityH: abilityHID > 0 ? try row.string("AbilityH_Name") : nil,
                eggGroup1ID: eggGroup1ID,
                eggGroup2ID: eggGroup2ID > 0 ? eggGroup2ID : nil,
                eggGroup1: eggGroup1ID > 0 ? try row.string("EggGroup1_Name") : "",
                eggGroup2: eggGroup2ID > 0 ? try row.string("EggGroup2_Name") : nil,
                colorID: try row.int("PM_Color_ID"),
                color: try row.string("Color_Name"),
                shapeID: try row.int("PM_Shape_ID"),
                genderRatioID: try row.int("PM_GenderRatio_ID"),
                genderRatio: try row.string("GenderRatio_Name"),
                evoStageID: try row.int("PM_EvoStage_ID"),
                evoStageMax: try row.int("PM_EvoStage_Max"),
                evoStage: try row.string("EvoStage_Name"),
                baseStats: BaseStats(
                    hp: try row.int("BS_HP"),
                    attack: try row.int("BS_ATK"),
                    defense: try row.int("BS_DEF"),
                    spAttack: try row.int("BS_SPATK"),
                    spDefense: try row.int("BS_SPDEF"),
                    speed: try row.int("BS_SPD")
                ),
                evTotal: try row.int("EV_TTL")
            )
            result.append(pokemon)
        }
        return result
    }
}
