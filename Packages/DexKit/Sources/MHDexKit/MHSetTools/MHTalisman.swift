//
//  MHTalisman.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A user-owned talisman, matching `Form_Dex_Asf_Tls` and its `MyTalisman.csv`.
public struct MHTalisman: Identifiable, Hashable, Codable, Sendable {
    static let rarityRange = 1...10
    static let slotRange = 0...3
    static let pointsRange = -10...14

    public var id: UUID
    public var rarity: Int
    public var slots: Int
    public var skillTree1ID: Int
    public var skillTree1Points: Int
    /// `nil` when the talisman has only one skill (`-1` in `MyTalisman.csv`).
    public var skillTree2ID: Int?
    public var skillTree2Points: Int

    /// The 16 px talisman icon (`Amr_0601`…`Amr_0610`), matching part 6 lookup.
    var iconName: String {
        String(format: "Amr_06%02d", rarity)
    }

    /// Whether the talisman is valid to save from the editor: valid ranges, non-zero points
    /// on each chosen skill tree, and distinct skill trees when a second one is set.
    var isValidForEditing: Bool {
        guard Self.rarityRange.contains(rarity),
              Self.slotRange.contains(slots),
              Self.pointsRange.contains(skillTree1Points),
              skillTree1Points != 0 else {
            return false
        }
        if let skillTree2ID {
            return skillTree2ID != skillTree1ID
                && Self.pointsRange.contains(skillTree2Points)
                && skillTree2Points != 0
        }
        return true
    }

    public init(
        id: UUID = UUID(),
        rarity: Int = 1,
        slots: Int = 0,
        skillTree1ID: Int,
        skillTree1Points: Int = 1,
        skillTree2ID: Int? = nil,
        skillTree2Points: Int = 0
    ) {
        self.id = id
        self.rarity = rarity
        self.slots = slots
        self.skillTree1ID = skillTree1ID
        self.skillTree1Points = skillTree1Points
        self.skillTree2ID = skillTree2ID
        self.skillTree2Points = skillTree2ID == nil ? 0 : skillTree2Points
    }
}

/// CSV parsing and formatting for the exe's headerless 6-column `MyTalisman.csv`.
public enum MHTalismanCSV {
    public enum Error: LocalizedError, Equatable, Sendable {
        case invalidFormat(line: Int)
        case outOfRange(line: Int)
        case unknownSkillTree(line: Int, id: Int)

        public var errorDescription: String? {
            switch self {
            case .invalidFormat(let line):
                String(localized: "Line \(line) does not have 6 comma-separated integers.", bundle: .module)
            case .outOfRange(let line):
                String(localized: "Line \(line) has a rarity, slot count, or skill point value out of range.", bundle: .module)
            case .unknownSkillTree(let line, let id):
                String(localized: "Line \(line) references an unknown skill tree (\(id)).", bundle: .module)
            }
        }
    }

    /// Parses the exe's headerless 6-column `MyTalisman.csv`:
    /// `Rare,Slot,SklTree1_ID,SklTree1_Pt,SklTree2_ID,SklTree2_Pt`.
    public static func parse(_ text: String, validSkillTreeIDs: Set<Int>? = nil) throws(Error) -> [MHTalisman] {
        var cleaned = text
        if cleaned.hasPrefix("\u{FEFF}") {
            cleaned.removeFirst()
        }
        let normalized = cleaned
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var result: [MHTalisman] = []
        for (index, rawLine) in normalized.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let lineNumber = index + 1
            let fields = line.split(separator: ",", omittingEmptySubsequences: false).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard fields.count == 6,
                  let rarity = Int(fields[0]),
                  let slots = Int(fields[1]),
                  let tree1ID = Int(fields[2]),
                  let tree1Pt = Int(fields[3]),
                  let rawTree2ID = Int(fields[4]),
                  let rawTree2Pt = Int(fields[5]) else {
                throw .invalidFormat(line: lineNumber)
            }

            let tree2ID: Int? = rawTree2ID == -1 ? nil : rawTree2ID
            let tree2Pt = tree2ID == nil ? 0 : rawTree2Pt

            guard MHTalisman.rarityRange.contains(rarity),
                  MHTalisman.slotRange.contains(slots),
                  MHTalisman.pointsRange.contains(tree1Pt),
                  tree2ID == nil || MHTalisman.pointsRange.contains(tree2Pt) else {
                throw .outOfRange(line: lineNumber)
            }

            if let validSkillTreeIDs {
                guard validSkillTreeIDs.contains(tree1ID) else {
                    throw .unknownSkillTree(line: lineNumber, id: tree1ID)
                }
                if let tree2ID, !validSkillTreeIDs.contains(tree2ID) {
                    throw .unknownSkillTree(line: lineNumber, id: tree2ID)
                }
            }

            result.append(MHTalisman(
                rarity: rarity,
                slots: slots,
                skillTree1ID: tree1ID,
                skillTree1Points: tree1Pt,
                skillTree2ID: tree2ID,
                skillTree2Points: tree2Pt
            ))
        }
        return result
    }

    /// Formats talismans in the exe's `MyTalisman.csv` format (6 columns, CRLF line endings).
    public static func format(_ talismans: [MHTalisman]) -> String {
        guard !talismans.isEmpty else { return "" }
        return talismans.map { talisman in
            let tree2ID = talisman.skillTree2ID ?? -1
            let tree2Pt = talisman.skillTree2ID == nil ? 0 : talisman.skillTree2Points
            return "\(talisman.rarity),\(talisman.slots),\(talisman.skillTree1ID),\(talisman.skillTree1Points),\(tree2ID),\(tree2Pt)"
        }.joined(separator: "\r\n") + "\r\n"
    }
}

/// A skill tree choice for the talisman editor and list, from `ID_SklTree_Name` without `-1`.
public struct MHTalismanSkillTreeOption: Hashable, Sendable {
    public let id: Int
    let name: String
}

/// Queries for talisman skill tree choices.
public enum MHTalismanQueries {
    public static func skillTreeOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MHTalismanSkillTreeOption] {
        try await database.rows("""
            SELECT SklTree_ID, \(language.column("SklTree_Name_")) AS SklTree_Name
            FROM ID_SklTree_Name
            WHERE SklTree_ID > 0
            ORDER BY SklTree_ID
            """).map { row throws(DatabaseError) in
            MHTalismanSkillTreeOption(id: try row.int("SklTree_ID"), name: try row.string("SklTree_Name"))
        }
    }
}
