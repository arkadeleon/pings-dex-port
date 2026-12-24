//
//  RiseTalisman.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A user-owned Rise / Sunbreak talisman with tiered decoration slots (`0…4` × 3)
/// and up to two level-based skills.
struct RiseTalisman: Identifiable, Hashable, Codable, Sendable {
    static let rarityRange = 1...10
    static let slotLevelRange = 0...4
    static let skillLevelRange = 1...7

    var id: UUID
    var rarity: Int
    var slot1: Int
    var slot2: Int
    var slot3: Int
    /// `0` when the talisman has no skills (slots only).
    var skillTree1ID: Int
    var skillTree1Level: Int
    /// `nil` when the talisman has fewer than two skills.
    var skillTree2ID: Int?
    var skillTree2Level: Int

    /// Tiered decoration slots normalized in descending order (e.g. `4-1-1`, `3-2-1`).
    var slotLevels: SlotLevels {
        let sorted = [slot1, slot2, slot3].sorted(by: >)
        return SlotLevels(sorted[0], sorted[1], sorted[2])
    }

    /// `Amr_0601`…`Amr_0610`.
    var iconName: String {
        String(format: "Amr_06%02d", rarity)
    }

    /// Whether the talisman has valid ranges, distinct skills, and at least one skill or slot.
    var isValidForEditing: Bool {
        guard Self.rarityRange.contains(rarity),
              Self.slotLevelRange.contains(slot1),
              Self.slotLevelRange.contains(slot2),
              Self.slotLevelRange.contains(slot3) else {
            return false
        }
        let hasSkill1 = skillTree1ID > 0
        let hasSkill2 = (skillTree2ID ?? 0) > 0
        if hasSkill1 && !Self.skillLevelRange.contains(skillTree1Level) {
            return false
        }
        if hasSkill2 {
            guard hasSkill1,
                  skillTree2ID != skillTree1ID,
                  Self.skillLevelRange.contains(skillTree2Level) else {
                return false
            }
        }
        return hasSkill1 || !slotLevels.isEmpty
    }

    init(
        id: UUID = UUID(),
        rarity: Int = 10,
        slot1: Int = 0,
        slot2: Int = 0,
        slot3: Int = 0,
        skillTree1ID: Int = 0,
        skillTree1Level: Int = 0,
        skillTree2ID: Int? = nil,
        skillTree2Level: Int = 0
    ) {
        self.id = id
        self.rarity = rarity
        let sorted = [slot1, slot2, slot3].sorted(by: >)
        self.slot1 = sorted[0]
        self.slot2 = sorted[1]
        self.slot3 = sorted[2]
        self.skillTree1ID = skillTree1ID
        self.skillTree1Level = skillTree1ID > 0 ? skillTree1Level : 0
        if let tree2 = skillTree2ID, tree2 > 0, tree2 != skillTree1ID {
            self.skillTree2ID = tree2
            self.skillTree2Level = skillTree2Level
        } else {
            self.skillTree2ID = nil
            self.skillTree2Level = 0
        }
    }
}

/// CSV import/export for `MyTalisman.csv`:
/// `Rare,Slot1,Slot2,Slot3,SklTree1_ID,SklTree1_Lv,SklTree2_ID,SklTree2_Lv`.
enum RiseTalismanCSV {
    enum ParseError: LocalizedError, Equatable, Sendable {
        case invalidFormat(line: Int)
        case outOfRange(line: Int)
        case unknownSkillTree(line: Int, id: Int)

        var errorDescription: String? {
            switch self {
            case .invalidFormat(let line):
                String(localized: "Line \(line) does not have 8 comma-separated integers.", bundle: .module)
            case .outOfRange(let line):
                String(localized: "Line \(line) has a rarity, slot level, or skill level out of range.", bundle: .module)
            case .unknownSkillTree(let line, let id):
                String(localized: "Line \(line) references an unknown skill tree (\(id)).", bundle: .module)
            }
        }
    }

    static func parse(_ text: String, validSkillTreeIDs: Set<Int>? = nil) throws(ParseError) -> [RiseTalisman] {
        var cleaned = text
        if cleaned.hasPrefix("\u{FEFF}") {
            cleaned.removeFirst()
        }
        let normalized = cleaned
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var result: [RiseTalisman] = []
        for (index, rawLine) in normalized.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let lineNumber = index + 1
            let fields = line.split(separator: ",", omittingEmptySubsequences: false).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard fields.count == 8,
                  let rarity = Int(fields[0]),
                  let slot1 = Int(fields[1]),
                  let slot2 = Int(fields[2]),
                  let slot3 = Int(fields[3]),
                  let rawTree1ID = Int(fields[4]),
                  let rawTree1Lv = Int(fields[5]),
                  let rawTree2ID = Int(fields[6]),
                  let rawTree2Lv = Int(fields[7]) else {
                throw .invalidFormat(line: lineNumber)
            }

            let tree1ID = rawTree1ID > 0 ? rawTree1ID : 0
            let tree1Lv = tree1ID > 0 ? rawTree1Lv : 0
            let tree2ID: Int? = rawTree2ID > 0 ? rawTree2ID : nil
            let tree2Lv = tree2ID != nil ? rawTree2Lv : 0

            guard RiseTalisman.rarityRange.contains(rarity),
                  RiseTalisman.slotLevelRange.contains(slot1),
                  RiseTalisman.slotLevelRange.contains(slot2),
                  RiseTalisman.slotLevelRange.contains(slot3),
                  tree1ID == 0 || RiseTalisman.skillLevelRange.contains(tree1Lv),
                  tree2ID == nil || RiseTalisman.skillLevelRange.contains(tree2Lv) else {
                throw .outOfRange(line: lineNumber)
            }

            if let validSkillTreeIDs {
                if tree1ID > 0 && !validSkillTreeIDs.contains(tree1ID) {
                    throw .unknownSkillTree(line: lineNumber, id: tree1ID)
                }
                if let tree2ID, !validSkillTreeIDs.contains(tree2ID) {
                    throw .unknownSkillTree(line: lineNumber, id: tree2ID)
                }
            }

            result.append(RiseTalisman(
                rarity: rarity,
                slot1: slot1,
                slot2: slot2,
                slot3: slot3,
                skillTree1ID: tree1ID,
                skillTree1Level: tree1Lv,
                skillTree2ID: tree2ID,
                skillTree2Level: tree2Lv
            ))
        }
        return result
    }

    static func format(_ talismans: [RiseTalisman]) -> String {
        guard !talismans.isEmpty else { return "" }
        return talismans.map { talisman in
            let s = talisman.slotLevels
            let tree1ID = talisman.skillTree1ID > 0 ? talisman.skillTree1ID : -1
            let tree1Lv = talisman.skillTree1ID > 0 ? talisman.skillTree1Level : 0
            let tree2ID = talisman.skillTree2ID ?? -1
            let tree2Lv = talisman.skillTree2ID == nil ? 0 : talisman.skillTree2Level
            return "\(talisman.rarity),\(s.slot1),\(s.slot2),\(s.slot3),\(tree1ID),\(tree1Lv),\(tree2ID),\(tree2Lv)"
        }.joined(separator: "\r\n") + "\r\n"
    }
}

/// A skill tree option for talisman editors and pickers.
struct RiseTalismanSkillTreeOption: Hashable, Sendable {
    let id: Int
    let name: String
    let maxLevel: Int
    let color: Int

    var iconName: String {
        String(format: "SklTree_%02d", color)
    }
}

enum TalismanSkillTreeQuery {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [RiseTalismanSkillTreeOption] {
        try await database.rows("""
            SELECT T.SklTree_ID, N.\(language.column("SklTree_Name_")) AS SklTree_Name, T.MaxLv, T.Color
            FROM DB_SklTree AS T
            JOIN ID_SklTree_Name AS N ON T.SklTree_ID = N.SklTree_ID
            WHERE T.SklTree_ID > 0
            ORDER BY T.SklTree_ID
            """).map { row throws(DatabaseError) in
            RiseTalismanSkillTreeOption(
                id: try row.int("SklTree_ID"),
                name: try row.string("SklTree_Name"),
                maxLevel: try row.int("MaxLv"),
                color: try row.int("Color")
            )
        }
    }
}
