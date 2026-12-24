//
//  RiseArmorSet.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import Foundation

/// One of the seven equipment slots in an MHRS armor set (weapon, five armor pieces, and talisman).
enum RiseEquipmentSlot: Int, CaseIterable, Codable, Sendable {
    case weapon = 0
    case head = 1
    case chest = 2
    case arms = 3
    case waist = 4
    case legs = 5
    case talisman = 6

    var title: String {
        switch self {
        case .weapon: String(localized: "Weapon", table: "Dex")
        case .head: ArmorPart.head.title
        case .chest: ArmorPart.chest.title
        case .arms: ArmorPart.arms.title
        case .waist: ArmorPart.waist.title
        case .legs: ArmorPart.legs.title
        case .talisman: String(localized: "Talisman", table: "Dex")
        }
    }

    var armorPart: ArmorPart? {
        ArmorPart(rawValue: rawValue)
    }

    var iconName: String {
        switch self {
        case .weapon: "Wpn_0101"
        case .head, .chest, .arms, .waist, .legs: String(format: "Amr_%02d01", rawValue)
        case .talisman: "Amr_0601"
        }
    }
}

/// A saved armor set for `.mhrsset` documents, supporting Rise / Sunbreak tiered slots (1–4)
/// and weapon Rampage decoration slots (1–3).
struct RiseArmorSet: Codable, Hashable, Sendable {
    var weaponSlot1: Int = 0
    var weaponSlot2: Int = 0
    var weaponSlot3: Int = 0
    var weaponRampageSlot: Int = 0
    var weaponRampageDecorationID: Int?

    var headID: Int?
    var chestID: Int?
    var armsID: Int?
    var waistID: Int?
    var legsID: Int?
    var talisman: RiseTalisman?

    /// Up to 3 decoration IDs per slot, positional (`index 0…2` corresponds to `slot1…3`).
    var weaponDecorations: [Int?] = [nil, nil, nil]
    var headDecorations: [Int?] = [nil, nil, nil]
    var chestDecorations: [Int?] = [nil, nil, nil]
    var armsDecorations: [Int?] = [nil, nil, nil]
    var waistDecorations: [Int?] = [nil, nil, nil]
    var legsDecorations: [Int?] = [nil, nil, nil]
    var talismanDecorations: [Int?] = [nil, nil, nil]

    var weaponSlotLevels: SlotLevels {
        SlotLevels(weaponSlot1, weaponSlot2, weaponSlot3, rampage: weaponRampageSlot)
    }

    func armorID(for part: ArmorPart) -> Int? {
        switch part {
        case .head: headID
        case .chest: chestID
        case .arms: armsID
        case .waist: waistID
        case .legs: legsID
        }
    }

    mutating func setArmorID(_ id: Int?, for part: ArmorPart) {
        switch part {
        case .head: headID = id
        case .chest: chestID = id
        case .arms: armsID = id
        case .waist: waistID = id
        case .legs: legsID = id
        }
    }

    func decorations(for slot: RiseEquipmentSlot) -> [Int?] {
        let raw: [Int?] = switch slot {
        case .weapon: weaponDecorations
        case .head: headDecorations
        case .chest: chestDecorations
        case .arms: armsDecorations
        case .waist: waistDecorations
        case .legs: legsDecorations
        case .talisman: talismanDecorations
        }
        return (0..<3).map { index in
            index < raw.count ? raw[index] : nil
        }
    }

    mutating func setDecorations(_ ids: [Int?], for slot: RiseEquipmentSlot) {
        let normalized = (0..<3).map { index in
            index < ids.count ? ids[index] : nil
        }
        switch slot {
        case .weapon: weaponDecorations = normalized
        case .head: headDecorations = normalized
        case .chest: chestDecorations = normalized
        case .arms: armsDecorations = normalized
        case .waist: waistDecorations = normalized
        case .legs: legsDecorations = normalized
        case .talisman: talismanDecorations = normalized
        }
    }

    mutating func setDecoration(_ id: Int?, at socketIndex: Int, in slot: RiseEquipmentSlot) {
        guard (0..<3).contains(socketIndex) else { return }
        var current = decorations(for: slot)
        current[socketIndex] = id
        setDecorations(current, for: slot)
    }

    // MARK: - Compact Set Code (38 comma-separated integers)

    /// Exports the set as 38 comma-separated integers:
    /// `[wpnS1, wpnS2, wpnS3, wpnSR, wpnRampDco, wpnD1, wpnD2, wpnD3,`
    /// ` headID, hD1, hD2, hD3, ..., legsID, lD1, lD2, lD3,`
    /// ` talS1, talS2, talS3, talT1, talL1, talT2, talL2, talD1, talD2, talD3]`.
    func exportSetCode() -> String {
        func padded(_ ids: [Int?]) -> [Int] {
            (0..<3).map { index in
                index < ids.count ? (ids[index] ?? 0) : 0
            }
        }

        var values: [Int] = [
            weaponSlot1,
            weaponSlot2,
            weaponSlot3,
            weaponRampageSlot,
            weaponRampageDecorationID ?? 0,
        ]
        values.append(contentsOf: padded(weaponDecorations))

        for part in ArmorPart.allCases {
            values.append(armorID(for: part) ?? 0)
            values.append(contentsOf: padded(decorations(for: RiseEquipmentSlot(rawValue: part.rawValue)!)))
        }

        if let talisman {
            let slots = talisman.slotLevels
            values.append(contentsOf: [
                slots.slot1,
                slots.slot2,
                slots.slot3,
                talisman.skillTree1ID > 0 ? talisman.skillTree1ID : -1,
                talisman.skillTree1ID > 0 ? talisman.skillTree1Level : 0,
                talisman.skillTree2ID ?? -1,
                talisman.skillTree2ID != nil ? talisman.skillTree2Level : 0,
            ])
        } else {
            values.append(contentsOf: [0, 0, 0, -1, 0, -1, 0])
        }
        values.append(contentsOf: padded(talismanDecorations))
        return values.map(String.init).joined(separator: ",")
    }

    init() {}

    init?(setCode: String) {
        let cleaned = setCode
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleaned.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count >= 38 else { return nil }

        var nums: [Int] = []
        nums.reserveCapacity(38)
        for part in parts.prefix(38) {
            guard let value = Int(part) else { return nil }
            nums.append(value)
        }

        func decosSlice(_ start: Int) -> [Int?] {
            (start..<(start + 3)).map { nums[$0] > 0 ? nums[$0] : nil }
        }

        guard (0...4).contains(nums[0]),
              (0...4).contains(nums[1]),
              (0...4).contains(nums[2]),
              (0...3).contains(nums[3]) else {
            return nil
        }

        weaponSlot1 = nums[0]
        weaponSlot2 = nums[1]
        weaponSlot3 = nums[2]
        weaponRampageSlot = nums[3]
        weaponRampageDecorationID = nums[4] > 0 ? nums[4] : nil
        weaponDecorations = decosSlice(5)

        headID = nums[8] > 0 ? nums[8] : nil
        headDecorations = decosSlice(9)
        chestID = nums[12] > 0 ? nums[12] : nil
        chestDecorations = decosSlice(13)
        armsID = nums[16] > 0 ? nums[16] : nil
        armsDecorations = decosSlice(17)
        waistID = nums[20] > 0 ? nums[20] : nil
        waistDecorations = decosSlice(21)
        legsID = nums[24] > 0 ? nums[24] : nil
        legsDecorations = decosSlice(25)

        let talS1 = nums[28]
        let talS2 = nums[29]
        let talS3 = nums[30]
        let talT1 = nums[31]
        let talL1 = nums[32]
        let talT2 = nums[33]
        let talL2 = nums[34]
        let talDecos = decosSlice(35)

        guard (0...4).contains(talS1),
              (0...4).contains(talS2),
              (0...4).contains(talS3),
              (0...7).contains(talL1),
              (0...7).contains(talL2) else {
            return nil
        }

        if talS1 > 0 || talS2 > 0 || talS3 > 0 || talT1 > 0 || talT2 > 0 {
            let tree1ID = talT1 > 0 ? talT1 : (talT2 > 0 ? talT2 : 0)
            let tree1Lv = talT1 > 0 ? talL1 : (talT2 > 0 ? talL2 : 0)
            let tree2ID: Int? = (talT1 > 0 && talT2 > 0 && talT2 != talT1) ? talT2 : nil
            let tree2Lv = tree2ID != nil ? talL2 : 0
            talisman = RiseTalisman(
                rarity: 10,
                slot1: talS1,
                slot2: talS2,
                slot3: talS3,
                skillTree1ID: tree1ID,
                skillTree1Level: tree1Lv,
                skillTree2ID: tree2ID,
                skillTree2Level: tree2Lv
            )
            talismanDecorations = talDecos
        } else {
            talisman = nil
            talismanDecorations = [nil, nil, nil]
        }
    }
}
