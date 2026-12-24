//
//  PokemonDetail.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Full detail model for one Pokémon form (`DB_PM_Basic`, `DB_PM_AdvVSType`, `DB_PM_Evo`, `ID_PM_Des22`…`29`).
struct PokemonDetail: Sendable {
    struct AbilitySlot: Hashable, Sendable {
        let id: Int
        let name: String
        let isHidden: Bool
    }

    struct EVYield: Hashable, Sendable {
        let hp: Int
        let attack: Int
        let defense: Int
        let spAttack: Int
        let spDefense: Int
        let speed: Int
        let total: Int

        /// Localized non-zero EV entries (e.g. `"1 Sp. Atk"`).
        var summaryParts: [(stat: PokeStat, value: Int)] {
            [
                (.hp, hp),
                (.attack, attack),
                (.defense, defense),
                (.spAttack, spAttack),
                (.spDefense, spDefense),
                (.speed, speed),
            ].filter { $0.value > 0 }
        }
    }

    struct AbilityMatchup: Hashable, Sendable {
        let abilityID: Int
        let abilityName: String
        let multipliers: [PokeType : Double]
    }

    struct EvolutionStep: Hashable, Sendable {
        let fromID: Int
        let fromDexNumber: Int
        let fromName: String
        let fromForme: String
        let toID: Int
        let toDexNumber: Int
        let toName: String
        let toForme: String
        let evoTypeID: Int
        let method: String
        let condition: String?
        let conditionLink: DexDestination?

        var fromDisplayName: String {
            fromForme.isEmpty ? fromName : "\(fromName) (\(fromForme))"
        }

        var toDisplayName: String {
            toForme.isEmpty ? toName : "\(toName) (\(toForme))"
        }

        var fromIconName: String {
            String(format: "PM_Small_%04d", fromID)
        }

        var toIconName: String {
            String(format: "PM_Small_%04d", toID)
        }
    }

    struct PokedexDescription: Hashable, Sendable {
        let gameID: Int
        let gameName: String
        let text: String
    }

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
    let shapeID: Int
    let color: String
    let abilities: [AbilitySlot]
    let eggGroups: [String]
    let genderRatio: String
    let catchRate: Int
    let hatchCycles: Int
    let baseTameness: Int
    let baseExp: Int
    let expAt100: Int
    let heightInches: Int
    let heightMeters: Double
    let weightPounds: Double
    let weightKilograms: Double
    let baseStats: BaseStats
    let evYield: EVYield
    let evoFamilyID: Int
    let evoStage: String
    let normalMatchups: [PokeType : Double]
    let inverseMatchups: [PokeType : Double]
    let abilityMatchups: [AbilityMatchup]
    let typeNames: [PokeType : String]
    let evolutions: [EvolutionStep]
    let descriptions: [PokedexDescription]

    var displayName: String {
        forme.isEmpty ? name : "\(name) (\(forme))"
    }

    var artworkName: String {
        String(format: "PM_Big_%04d", id)
    }

    var shapeIconName: String? {
        shapeID > 0 ? String(format: "PM_Shape_%02d", shapeID) : nil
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

    var formattedHeight: String {
        let feet = heightInches / 12
        let inches = heightInches % 12
        return String(format: "%.1f m (%d′%02d″)", heightMeters, feet, inches)
    }

    var formattedWeight: String {
        String(format: "%.1f kg (%.1f lbs)", weightKilograms, weightPounds)
    }

    /// Loads the complete detail record for Pokémon `id` (`PM_ID`) in `language`.
    static func load(id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PokemonDetail? {
        let l = language.rawValue
        let basicSQL = """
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
            a.PM_Shape_ID,
            a.PM_CatchRate,
            a.PM_HatchCycle,
            a.PM_BaseTameness,
            a.PM_Exp,
            a.PM_Exp100,
            a.PM_Height_0,
            a.PM_Height_1,
            a.PM_Weight_0,
            a.PM_Weight_1,
            a.BS_HP, a.BS_ATK, a.BS_DEF, a.BS_SPATK, a.BS_SPDEF, a.BS_SPD,
            a.EV_HP, a.EV_ATK, a.EV_DEF, a.EV_SPATK, a.EV_SPDEF, a.EV_SPD, a.EV_TTL,
            a.PM_VSType1, a.PM_VSType2, a.PM_VSType3, a.PM_VSType4, a.PM_VSType5, a.PM_VSType6,
            a.PM_VSType7, a.PM_VSType8, a.PM_VSType9, a.PM_VSType10, a.PM_VSType11, a.PM_VSType12,
            a.PM_VSType13, a.PM_VSType14, a.PM_VSType15, a.PM_VSType16, a.PM_VSType17, a.PM_VSType18,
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
            e.PM_EvoFamily,
            COALESCE(NULLIF(es.PM_EvoStage_\(l), ''), es.PM_EvoStage_0) AS EvoStage_Name,
            COALESCE(NULLIF(d22.PM_Des_\(l), ''), d22.PM_Des_0) AS PM_Des22,
            COALESCE(NULLIF(d23.PM_Des_\(l), ''), d23.PM_Des_0) AS PM_Des23,
            COALESCE(NULLIF(d24.PM_Des_\(l), ''), d24.PM_Des_0) AS PM_Des24,
            COALESCE(NULLIF(d25.PM_Des_\(l), ''), d25.PM_Des_0) AS PM_Des25,
            COALESCE(NULLIF(d26.PM_Des_\(l), ''), d26.PM_Des_0) AS PM_Des26,
            COALESCE(NULLIF(d27.PM_Des_\(l), ''), d27.PM_Des_0) AS PM_Des27,
            COALESCE(NULLIF(d28.PM_Des_\(l), ''), d28.PM_Des_0) AS PM_Des28,
            COALESCE(NULLIF(d29.PM_Des_\(l), ''), d29.PM_Des_0) AS PM_Des29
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
        JOIN ID_PM_Des22 AS d22 ON a.PM_Des_ID22 = d22.PM_Des_ID
        JOIN ID_PM_Des23 AS d23 ON a.PM_Des_ID22 = d23.PM_Des_ID
        JOIN ID_PM_Des24 AS d24 ON a.PM_Des_ID22 = d24.PM_Des_ID
        JOIN ID_PM_Des25 AS d25 ON a.PM_Des_ID22 = d25.PM_Des_ID
        JOIN ID_PM_Des26 AS d26 ON a.PM_Des_ID26 = d26.PM_Des_ID
        JOIN ID_PM_Des27 AS d27 ON a.PM_Des_ID26 = d27.PM_Des_ID
        JOIN ID_PM_Des28 AS d28 ON a.PM_Des_ID28 = d28.PM_Des_ID
        JOIN ID_PM_Des29 AS d29 ON a.PM_Des_ID28 = d29.PM_Des_ID
        WHERE a.PM_ID = ?
        """

        guard let row = try await database.rows(basicSQL, [.integer(Int64(id))]).first else {
            return nil
        }

        let type1ID = try row.int("Type1_ID")
        let type2ID = try row.int("Type2_ID")
        guard let type1 = PokeType(rawValue: type1ID) else { return nil }
        let type2 = type2ID > 0 ? PokeType(rawValue: type2ID) : nil

        let formeID = try row.int("PM_Forme_ID")
        let evoFamilyID = try row.int("PM_EvoFamily")

        var abilities: [AbilitySlot] = []
        let ab1ID = try row.int("Ability1_ID")
        let ab2ID = try row.int("Ability2_ID")
        let abHID = try row.int("AbilityH_ID")
        if ab1ID > 0 {
            abilities.append(AbilitySlot(id: ab1ID, name: try row.string("Ability1_Name"), isHidden: false))
        }
        if ab2ID > 0 && ab2ID != ab1ID {
            abilities.append(AbilitySlot(id: ab2ID, name: try row.string("Ability2_Name"), isHidden: false))
        }
        if abHID > 0 && abHID != ab1ID && abHID != ab2ID {
            abilities.append(AbilitySlot(id: abHID, name: try row.string("AbilityH_Name"), isHidden: true))
        }

        var eggGroups: [String] = []
        let eg1ID = try row.int("PM_EggGroup1_ID")
        let eg2ID = try row.int("PM_EggGroup2_ID")
        if eg1ID > 0 { eggGroups.append(try row.string("EggGroup1_Name")) }
        if eg2ID > 0 && eg2ID != eg1ID { eggGroups.append(try row.string("EggGroup2_Name")) }

        var normalMatchups: [PokeType : Double] = [:]
        for attacking in PokeType.allCases {
            normalMatchups[attacking] = try row.double("PM_VSType\(attacking.rawValue)")
        }

        let inverseChart = try await TypeEffectiveness.load(rule: .inverse, in: database)
        var inverseMatchups: [PokeType : Double] = [:]
        for attacking in PokeType.allCases {
            inverseMatchups[attacking] = inverseChart.multiplier(attacking: attacking, defending: type1, secondary: type2)
        }

        let typeNames = try await PokeType.localizedNames(in: database, language: language)
        let gameNames = try await GameVersion.databaseNames(in: database, language: language)

        // Ability-modified defensive matchups (only include abilities that change at least one multiplier)
        let advSQL = """
        SELECT
            v.Ability_ID,
            COALESCE(NULLIF(ab.AB_Name_\(l), ''), ab.AB_Name_0) AS Ability_Name,
            v.PM_AdvVSType1, v.PM_AdvVSType2, v.PM_AdvVSType3, v.PM_AdvVSType4, v.PM_AdvVSType5, v.PM_AdvVSType6,
            v.PM_AdvVSType7, v.PM_AdvVSType8, v.PM_AdvVSType9, v.PM_AdvVSType10, v.PM_AdvVSType11, v.PM_AdvVSType12,
            v.PM_AdvVSType13, v.PM_AdvVSType14, v.PM_AdvVSType15, v.PM_AdvVSType16, v.PM_AdvVSType17, v.PM_AdvVSType18
        FROM DB_PM_AdvVSType AS v
        JOIN ID_AB_Name AS ab ON v.Ability_ID = ab.AB_ID
        WHERE v.PM_ID = ?
        ORDER BY v.ID
        """
        let advRows = try await database.rows(advSQL, [.integer(Int64(id))])
        var abilityMatchups: [AbilityMatchup] = []
        for advRow in advRows {
            let abID = try advRow.int("Ability_ID")
            let abName = try advRow.string("Ability_Name")
            var map: [PokeType : Double] = [:]
            var differs = false
            for attacking in PokeType.allCases {
                let value = try advRow.double("PM_AdvVSType\(attacking.rawValue)")
                map[attacking] = value
                if abs(value - (normalMatchups[attacking] ?? 1.0)) > 0.001 {
                    differs = true
                }
            }
            if differs {
                abilityMatchups.append(AbilityMatchup(abilityID: abID, abilityName: abName, multipliers: map))
            }
        }

        // Evolution chain for this family (all edges with PM_ID_Pre <> -1)
        let evolutions = try await loadEvolutions(familyID: evoFamilyID, in: database, language: language)

        // Pokédex descriptions (games 22...29)
        var descriptions: [PokedexDescription] = []
        for gameID in 22...29 {
            let raw = try row.string("PM_Des\(gameID)").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !raw.isEmpty, raw != "---" else { continue }
            descriptions.append(PokedexDescription(
                gameID: gameID,
                gameName: gameNames[gameID] ?? "Game \(gameID)",
                text: raw
            ))
        }

        return PokemonDetail(
            id: id,
            nationalDexNumber: try row.int("PM_ID_Dex1"),
            name: try row.string("PM_Name"),
            formeID: formeID,
            forme: formeID > 0 ? try row.string("PM_Forme") : "",
            species: try row.string("PM_Species"),
            type1: type1,
            type2: type2,
            type1Name: try row.string("Type1_Name"),
            type2Name: type2 != nil ? try row.string("Type2_Name") : nil,
            shapeID: try row.int("PM_Shape_ID"),
            color: try row.string("Color_Name"),
            abilities: abilities,
            eggGroups: eggGroups,
            genderRatio: try row.string("GenderRatio_Name"),
            catchRate: try row.int("PM_CatchRate"),
            hatchCycles: try row.int("PM_HatchCycle"),
            baseTameness: try row.int("PM_BaseTameness"),
            baseExp: try row.int("PM_Exp"),
            expAt100: try row.int("PM_Exp100"),
            heightInches: try row.int("PM_Height_0"),
            heightMeters: try row.double("PM_Height_1"),
            weightPounds: try row.double("PM_Weight_0"),
            weightKilograms: try row.double("PM_Weight_1"),
            baseStats: BaseStats(
                hp: try row.int("BS_HP"),
                attack: try row.int("BS_ATK"),
                defense: try row.int("BS_DEF"),
                spAttack: try row.int("BS_SPATK"),
                spDefense: try row.int("BS_SPDEF"),
                speed: try row.int("BS_SPD")
            ),
            evYield: EVYield(
                hp: try row.int("EV_HP"),
                attack: try row.int("EV_ATK"),
                defense: try row.int("EV_DEF"),
                spAttack: try row.int("EV_SPATK"),
                spDefense: try row.int("EV_SPDEF"),
                speed: try row.int("EV_SPD"),
                total: try row.int("EV_TTL")
            ),
            evoFamilyID: evoFamilyID,
            evoStage: try row.string("EvoStage_Name"),
            normalMatchups: normalMatchups,
            inverseMatchups: inverseMatchups,
            abilityMatchups: abilityMatchups,
            typeNames: typeNames,
            evolutions: evolutions,
            descriptions: descriptions
        )
    }

    // MARK: - Evolution Chain Loader

    /// EvoType IDs whose `PM_EvoSubType_ID` references `ID_IT_Name` (Item ID).
    private static let itemEvoTypes: Set<Int> = [3, 7, 18, 19, 20, 21, 28]
    /// EvoType IDs whose `PM_EvoSubType_ID` references `ID_MV_Name` (Move ID).
    private static let moveEvoTypes: Set<Int> = [22]
    /// EvoType IDs whose `PM_EvoSubType_ID` references `ID_PM_Name` (National Dex / Pokémon ID).
    private static let pokemonEvoTypes: Set<Int> = [23, 27]

    private static func loadEvolutions(
        familyID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [EvolutionStep] {
        let l = language.rawValue
        let sql = """
        SELECT
            e.PM_ID_Pre,
            e.PM_ID,
            e.PM_EvoType_ID,
            e.PM_EvoSubType_ID,
            COALESCE(NULLIF(et.PM_EvoType_\(l), ''), et.PM_EvoType_0) AS EvoType_Name,
            pre.PM_ID_Dex1 AS Pre_Dex,
            pre.PM_Forme_ID AS Pre_Forme_ID,
            COALESCE(NULLIF(pn.PM_Name_\(l), ''), pn.PM_Name_0) AS Pre_Name,
            COALESCE(NULLIF(pf.PM_Forme_\(l), ''), pf.PM_Forme_0) AS Pre_Forme,
            post.PM_ID_Dex1 AS Post_Dex,
            post.PM_Forme_ID AS Post_Forme_ID,
            COALESCE(NULLIF(qn.PM_Name_\(l), ''), qn.PM_Name_0) AS Post_Name,
            COALESCE(NULLIF(qf.PM_Forme_\(l), ''), qf.PM_Forme_0) AS Post_Forme
        FROM DB_PM_Evo AS e
        JOIN ID_PM_EvoType AS et ON e.PM_EvoType_ID = et.PM_EvoType_ID
        JOIN DB_PM_Basic AS pre ON e.PM_ID_Pre = pre.PM_ID
        JOIN ID_PM_Name AS pn ON pre.PM_ID_Dex1 = pn.PM_ID_Dex1
        JOIN ID_PM_Forme AS pf ON pre.PM_Forme_ID = pf.PM_Forme_ID
        JOIN DB_PM_Basic AS post ON e.PM_ID = post.PM_ID
        JOIN ID_PM_Name AS qn ON post.PM_ID_Dex1 = qn.PM_ID_Dex1
        JOIN ID_PM_Forme AS qf ON post.PM_Forme_ID = qf.PM_Forme_ID
        WHERE e.PM_ID_Pre <> -1 AND e.PM_EvoFamily = ?
        ORDER BY e.PM_EvoStage_ID, e.PM_ID
        """

        let rows = try await database.rows(sql, [.integer(Int64(familyID))])
        var steps: [EvolutionStep] = []
        steps.reserveCapacity(rows.count)

        for row in rows {
            let evoTypeID = try row.int("PM_EvoType_ID")
            let subTypeID = try row.int("PM_EvoSubType_ID")
            let (condition, conditionLink) = try await resolveEvolutionCondition(
                evoTypeID: evoTypeID,
                subTypeID: subTypeID,
                in: database,
                language: language
            )

            let preFormeID = try row.int("Pre_Forme_ID")
            let postFormeID = try row.int("Post_Forme_ID")

            steps.append(EvolutionStep(
                fromID: try row.int("PM_ID_Pre"),
                fromDexNumber: try row.int("Pre_Dex"),
                fromName: try row.string("Pre_Name"),
                fromForme: preFormeID > 0 ? try row.string("Pre_Forme") : "",
                toID: try row.int("PM_ID"),
                toDexNumber: try row.int("Post_Dex"),
                toName: try row.string("Post_Name"),
                toForme: postFormeID > 0 ? try row.string("Post_Forme") : "",
                evoTypeID: evoTypeID,
                method: try row.string("EvoType_Name"),
                condition: condition,
                conditionLink: conditionLink
            ))
        }
        return steps
    }

    private static func resolveEvolutionCondition(
        evoTypeID: Int,
        subTypeID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> (String?, DexDestination?) {
        guard subTypeID > 0 else { return (nil, nil) }
        let l = language.rawValue

        if itemEvoTypes.contains(evoTypeID) {
            let rows = try await database.rows(
                "SELECT COALESCE(NULLIF(IT_Name_\(l), ''), IT_Name_0) AS Name FROM ID_IT_Name WHERE IT_ID = ?",
                [.integer(Int64(subTypeID))]
            )
            let name: String? = if let first = rows.first { try first.string("Name") } else { nil }
            return (name, DexDestination(module: .item, entryID: subTypeID))
        }

        if moveEvoTypes.contains(evoTypeID) {
            let rows = try await database.rows(
                "SELECT COALESCE(NULLIF(MV_Name_\(l), ''), MV_Name_0) AS Name FROM ID_MV_Name WHERE MV_ID = ?",
                [.integer(Int64(subTypeID))]
            )
            let name: String? = if let first = rows.first { try first.string("Name") } else { nil }
            return (name, DexDestination(module: .move, entryID: subTypeID))
        }

        if pokemonEvoTypes.contains(evoTypeID) {
            let rows = try await database.rows(
                "SELECT COALESCE(NULLIF(PM_Name_\(l), ''), PM_Name_0) AS Name FROM ID_PM_Name WHERE PM_ID_Dex1 = ?",
                [.integer(Int64(subTypeID))]
            )
            let name: String? = if let first = rows.first { try first.string("Name") } else { nil }
            return (name, DexDestination(module: .pokemon, entryID: subTypeID))
        }

        // Level-based condition
        let lvPrefix = String(localized: "Level", table: "Dex")
        return ("\(lvPrefix) \(subTypeID)", nil)
    }
}
