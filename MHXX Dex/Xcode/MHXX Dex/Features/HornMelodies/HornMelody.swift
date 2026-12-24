//
//  HornMelody.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import DexAppKit
import Foundation

/// A hunting horn melody from form `n`'s query: `DB_HHSong` with its two recital effects'
/// names. `HHSong_ID` follows the sheet music (form `n`'s Sort by Sheet Music, the default) and
/// `HHSongRank_ID` the effects (Sort by Rank).
struct HornMelody: RowDecodable, Hashable, Sendable {
    let id: Int
    let rankOrder: Int
    /// `Note1_ID`…`Note4_ID`, 1–8 (`HHNote_n`); −1 ends a three-note melody.
    let notes: [Int]
    let effect: String
    /// Seconds, or −1 for none; the exe's `0;-;0` format shows −1 as "-".
    let duration: Int
    /// With the Maestro skill.
    let maestroDuration: Int
    let bonusEffect: String
    let bonusDuration: Int
    let bonusMaestroDuration: Int
    /// `ID_Wpn_HHSongCategory` 1–6, the second −1 when there's one category.
    let categoryIDs: [Int]

    var noteIconNames: [String] {
        notes.filter { $0 > 0 }.map(HornNote.iconName)
    }

    /// Whether the search matches, as form `n`'s `RecitalEffect_Name` or `RecitalEffect2_Name`
    /// `LIKE` does.
    func matches(_ search: (String) -> Bool) -> Bool {
        search(effect) || search(bonusEffect)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("HHSong_ID")
        rankOrder = try row.int("HHSongRank_ID")
        var notes: [Int] = []
        for n in 1...4 {
            notes.append(try row.int("Note\(n)_ID"))
        }
        self.notes = notes
        effect = try row.string("RecitalEffect_Name")
        duration = try row.int("Duration")
        maestroDuration = try row.int("Duration_M")
        bonusEffect = try row.string("RecitalEffect2_Name")
        bonusDuration = try row.int("Reload")
        bonusMaestroDuration = try row.int("Reload_M")
        categoryIDs = [try row.int("Category1_ID"), try row.int("Category2_ID")]
    }

    /// Form `n`'s list with every note box on, no category and no search, in sheet-music order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [HornMelody] {
        try await database.fetch(HornMelody.self, select(language) + " WHERE A.HHSong_ID > 0 ORDER BY A.HHSong_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> HornMelody? {
        try await database.fetchFirst(HornMelody.self, select(language) + " WHERE A.HHSong_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.HHSong_ID, HHSongRank_ID, Note1_ID, Note2_ID, Note3_ID, Note4_ID,
               B.\(language.column("Wpn_RecitalEffect_")) AS RecitalEffect_Name, Duration, Duration_M,
               C.\(language.column("Wpn_RecitalEffect_")) AS RecitalEffect2_Name, Reload, Reload_M, Category1_ID, Category2_ID
        FROM DB_HHSong AS A
        JOIN ID_Wpn_RecitalEffect AS B ON A.RecitalEffect_ID = B.Wpn_RecitalEffect_ID
        JOIN ID_Wpn_RecitalEffect AS C ON A.RecitalEffect2_ID = C.Wpn_RecitalEffect_ID
        """
    }

    /// The exe's `0;-;0` format: −1 (no duration) as a dash, 0 as "0".
    static func durationText(_ seconds: Int) -> String {
        seconds < 0 ? "–" : String(seconds)
    }

    // MARK: Detail

    static let sections = [
        DetailSectionSpec(id: "Weapons", title: String(localized: "Weapon", table: "Dex"), columns: [
            .name("Weapon", title: String(localized: "Weapon", table: "Dex"), width: 200),
        ] + (1...3).map { n in
            DetailColumn(id: "Note\(n)", title: HornNote.name(n), width: 26, showsTitle: false)
        }, autosaveName: "HornMelodyDetail.weapons"),
    ]

    /// The melody's notes, effects and durations, and the horns that play it (form `n`'s second
    /// grid, ordered by `Wpn_ID`).
    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let melody = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(title: melody.effect)
        var categories: [Int : String] = [:]
        for row in try await database.rows("SELECT Wpn_HHSongCategory_ID AS ID, \(language.column("Wpn_HHSongCategory_")) AS Name FROM ID_Wpn_HHSongCategory") {
            categories[try row.int("ID")] = try row.string("Name")
        }
        detail.badges = melody.categoryIDs.compactMap { categories[$0] }.filter { $0 != "---" }
        detail.stats = [
            (String(localized: "Notes"), melody.notes.filter { $0 > 0 }.map(HornNote.name).joined(separator: ", ")),
            (String(localized: "Duration", table: "Dex"), durationText(melody.duration)),
            (String(localized: "Maestro", table: "Dex"), durationText(melody.maestroDuration)),
            (String(localized: "BonusRecitalEffect", table: "Dex"), melody.bonusEffect == "---" ? "–" : melody.bonusEffect),
            (String(localized: "Bonus Duration"), durationText(melody.bonusDuration)),
            (String(localized: "Bonus Maestro"), durationText(melody.bonusMaestroDuration)),
        ]
        detail.statViews[0] = .icons(melody.noteIconNames)
        detail.rows["Weapons"] = try await database.rows("""
            SELECT A.Wpn_ID, C.\(language.column("Wpn_Name_")) AS Wpn_Name, HHNote1_ID, HHNote2_ID, HHNote3_ID, Wpn_Type_ID, Rare
            FROM DB_HHSongtoWpn AS A
            JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.HHSong_ID = ? ORDER BY A.Wpn_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            var values: [DetailValue] = [
                .icon(String(format: "Wpn_%02d%02d", try row.int("Wpn_Type_ID"), try row.int("Rare")), try row.string("Wpn_Name")),
            ]
            for n in 1...3 {
                let note = try row.int("HHNote\(n)_ID")
                values.append(note > 0 ? .icon(HornNote.iconName(note), "", accessibilityLabel: HornNote.name(note)) : .text(""))
            }
            return DetailRow(index: index, values: values, links: [0: Destination(module: .weapon, entryID: try row.int("Wpn_ID"))])
        }
        return detail
    }
}

/// Form `n`'s filter: its note boxes and its category checkbox + combo.
@MainActor
final class HornMelodyFilters {
    /// The exe's eight note boxes, enabled by a Note checkbox: each unchecked note adds
    /// `AND (Note1_ID <> n AND … Note4_ID <> n)`, hiding melodies that use it. All on is the
    /// exe's Note checkbox off.
    let notes = FilterGroup(
        title: String(localized: "Notes"),
        kind: .checkboxes,
        options: HornNote.ids.map { FilterGroup.Option(value: $0, title: HornNote.name($0), iconName: HornNote.iconName($0), isTitleHidden: true) },
        sortsByName: false
    )
    /// `AND (Category1_ID = n OR Category2_ID = n)`.
    let category = FilterGroup(title: String(localized: "Category", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [notes, category]
    }

    func matches(_ melody: HornMelody) -> Bool {
        melody.notes.allSatisfy { $0 < 1 || notes.selection.contains($0) }
            && category.selection.allSatisfy { melody.categoryIDs.contains($0) }
    }

    /// `ID_Wpn_HHSongCategory` without its "---" row, as the combo lists it.
    nonisolated static func categoryOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("SELECT Wpn_HHSongCategory_ID AS ID, \(language.column("Wpn_HHSongCategory_")) AS Name FROM ID_Wpn_HHSongCategory WHERE Wpn_HHSongCategory_ID > 0 ORDER BY 1").map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
    }
}
