//
//  BowgunAmmo.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import DexAppKit
import Foundation

/// One of form `k`'s 41 ammo rows (`A01`…`A41` in `DB_BGAmmo`), with its levels.
nonisolated struct Ammo: Hashable, Sendable {
    /// `A01`…`A41`, the prefix of its `DB_BGAmmo` columns.
    let code: String
    /// The ammo's name in the `Dex` table, such as `AmmoNormalS`.
    let key: String
    /// Each level's ammo item, whose icon form `k` paints over the level's column
    /// (`Itm_0099` for Normal S Lv1).
    let itemIDs: [Int]
    /// Whether form `k` checks its Show box at first, which shows its columns.
    var isShownByDefault = false

    var name: String {
        String(localized: String.LocalizationValue(key), table: "Dex")
    }

    var levels: ClosedRange<Int> {
        1...itemIDs.count
    }

    /// A level's column ID, such as `A01_1`, which also names its `DB_BGAmmo` columns.
    func columnID(level: Int) -> String {
        "\(code)_\(level)"
    }

    /// "Normal S Lv1", or just the name for ammo with one level.
    func title(level: Int) -> String {
        itemIDs.count == 1 ? name : "\(name) Lv\(level)"
    }

    /// Form `k`'s rows, in the order of its labels (method `ᜄ`). Levels and icons come from
    /// its checkboxes and its header painting (methods `ᜁ` and `ᜀ`).
    static let all: [Ammo] = [
        Ammo(code: "A01", key: "AmmoNormalS", itemIDs: [99, 100, 101], isShownByDefault: true),
        Ammo(code: "A02", key: "AmmoPierceS", itemIDs: [102, 103, 104], isShownByDefault: true),
        Ammo(code: "A03", key: "AmmoPelletS", itemIDs: [105, 106, 107]),
        Ammo(code: "A04", key: "AmmoCragS", itemIDs: [108, 109, 110]),
        Ammo(code: "A05", key: "AmmoClustS", itemIDs: [111, 112, 113]),
        Ammo(code: "A06", key: "AmmoFlamingS", itemIDs: [114, 2896]),
        Ammo(code: "A07", key: "AmmoWaterS", itemIDs: [115, 2897]),
        Ammo(code: "A08", key: "AmmoThunderS", itemIDs: [116, 2898]),
        Ammo(code: "A09", key: "AmmoFreezeS", itemIDs: [117, 2899]),
        Ammo(code: "A10", key: "AmmoDragonS", itemIDs: [118, 2900]),
        Ammo(code: "A11", key: "AmmoPoisonS", itemIDs: [119, 120], isShownByDefault: true),
        Ammo(code: "A12", key: "AmmoParaS", itemIDs: [121, 122], isShownByDefault: true),
        Ammo(code: "A13", key: "AmmoSleepS", itemIDs: [123, 124], isShownByDefault: true),
        Ammo(code: "A14", key: "AmmoExhaustS", itemIDs: [125, 126], isShownByDefault: true),
        Ammo(code: "A15", key: "AmmoRecoverS", itemIDs: [127, 128], isShownByDefault: true),
        Ammo(code: "A16", key: "AmmoPaintS", itemIDs: [129]),
        Ammo(code: "A17", key: "AmmoTranqS", itemIDs: [130]),
        Ammo(code: "A18", key: "AmmoGravelS", itemIDs: [2881]),
        Ammo(code: "A19", key: "AmmoWyvernFireS", itemIDs: [2882]),
        Ammo(code: "A20", key: "AmmoSlicingS", itemIDs: [2883, 2884]),
        Ammo(code: "A21", key: "AmmoBlastS", itemIDs: [2885, 2886]),
        Ammo(code: "A22", key: "AmmoDemonS", itemIDs: [2887, 2888]),
        Ammo(code: "A23", key: "AmmoArmorS", itemIDs: [2889, 2890]),
        Ammo(code: "A24", key: "AmmoDemonArmorS", itemIDs: [2921]),
        Ammo(code: "A25", key: "AmmoStrongS", itemIDs: [2891, 2892]),
        Ammo(code: "A26", key: "AmmoStrikeS", itemIDs: [2893, 2894]),
        Ammo(code: "A27", key: "AmmoStingS", itemIDs: [2895]),
        Ammo(code: "A28", key: "AmmoFlPierceS", itemIDs: [2901, 2902]),
        Ammo(code: "A29", key: "AmmoWaPierceS", itemIDs: [2903, 2904]),
        Ammo(code: "A30", key: "AmmoThPierceS", itemIDs: [2905, 2906]),
        Ammo(code: "A31", key: "AmmoFrPierceS", itemIDs: [2907, 2908]),
        Ammo(code: "A32", key: "AmmoLargeShellS", itemIDs: [2909, 2910]),
        Ammo(code: "A33", key: "AmmoDistanceS", itemIDs: [2911, 2912]),
        Ammo(code: "A34", key: "AmmoExplosiveGrenade", itemIDs: [2913]),
        Ammo(code: "A35", key: "AmmoShrapnel", itemIDs: [2914]),
        Ammo(code: "A36", key: "AmmoStrongLightS", itemIDs: [2915]),
        Ammo(code: "A37", key: "AmmoToxicS", itemIDs: [2916]),
        Ammo(code: "A38", key: "AmmoFlashS", itemIDs: [2917]),
        Ammo(code: "A39", key: "AmmoDungS", itemIDs: [2918]),
        Ammo(code: "A40", key: "AmmoHealS", itemIDs: [2919]),
        Ammo(code: "A41", key: "AmmoWideRangeS", itemIDs: [2920]),
    ]
}

/// A light or heavy bowgun's ammo, from form `k`'s query over `DB_BGAmmo`.
nonisolated struct BowgunAmmo: RowDecodable, Hashable, Sendable {
    /// One level of one ammo.
    struct Load: Hashable, Sendable {
        /// Rounds per load; 0 or −1 can't be loaded.
        let quantity: Int
        /// Rounds per special fire (rapid fire or crouching fire); 0 or −1 for none.
        let specialQuantity: Int
        /// `Axx_n_Default` for A01–A17, `nil` elsewhere. The exe greys a loadable level whose
        /// value is 0.
        let isDefault: Bool?
    }

    let id: Int
    let name: String
    /// `Wpn_Type_ID`: 12 light, 13 heavy.
    let type: Int
    let rarity: Int
    /// By column ID, such as `A01_1`.
    let loads: [String: Load]

    var iconName: String {
        String(format: "Wpn_%02d%02d", type, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Wpn_ID")
        name = try row.string("Wpn_Name")
        type = try row.int("Wpn_Type_ID")
        rarity = try row.int("Rare")
        var loads: [String: Load] = [:]
        for ammo in Ammo.all {
            for level in ammo.levels {
                let column = ammo.columnID(level: level)
                // Only A01–A17 have Default columns.
                let isDefault = row["\(column)_Default"] == nil ? nil : try row.optionalInt("\(column)_Default")
                loads[column] = Load(
                    quantity: try row.int("\(column)_Qty"),
                    specialQuantity: try row.int("\(column)_SpQty"),
                    isDefault: isDefault.map { $0 != 0 }
                )
            }
        }
        self.loads = loads
    }

    /// What form `k`'s checkboxes test for `ammo`: levels it loads (1–3) and levels it can
    /// special-fire (4–6).
    func capabilities(of ammo: Ammo) -> Set<Int> {
        var values: Set<Int> = []
        for level in ammo.levels {
            guard let load = loads[ammo.columnID(level: level)] else { continue }
            if load.quantity > 0 { values.insert(level) }
            if load.specialQuantity > 0 { values.insert(level + 3) }
        }
        return values
    }

    /// Every bowgun, as form `k`'s query with every box off and no name search, in `Wpn_ID`
    /// order. `DB_BGAmmo` lists all 1,421 light and heavy bowguns.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [BowgunAmmo] {
        try await database.fetch(BowgunAmmo.self, """
            SELECT A.*, B.\(language.column("Wpn_Name_")) AS Wpn_Name, C.Wpn_Type_ID, C.Rare
            FROM DB_BGAmmo AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN DB_Wpn AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.Wpn_ID > 0 ORDER BY A.Wpn_ID
            """)
    }
}
