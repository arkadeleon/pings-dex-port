//
//  MHArmorSet.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import Foundation

/// One of the seven equipment slots in an armor set (weapon slots, five armor pieces, and
/// talisman), in the order the exe's Set Builder displays and calculates them.
public enum MHEquipmentSlot: Int, CaseIterable, Codable, Sendable {
    case weapon = 0
    case head = 1
    case chest = 2
    case arms = 3
    case waist = 4
    case legs = 5
    case talisman = 6

    public var title: String {
        switch self {
        case .weapon: String(localized: "Weapon", bundle: .module)
        case .head: ArmorPart.head.title
        case .chest: ArmorPart.chest.title
        case .arms: ArmorPart.arms.title
        case .waist: ArmorPart.waist.title
        case .legs: ArmorPart.legs.title
        case .talisman: String(localized: "Talisman", bundle: .module)
        }
    }

    public var armorPart: ArmorPart? {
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

/// A saved armor set for `.mh4gset` documents (`Form_Dex_Asb`).
public struct MHArmorSet: Codable, Hashable, Sendable {
    public var weaponSlots: Int = 0
    public var headID: Int?
    public var chestID: Int?
    public var armsID: Int?
    public var waistID: Int?
    public var legsID: Int?
    public var talisman: MHTalisman?

    public var weaponJewels: [Int] = []
    public var headJewels: [Int] = []
    public var chestJewels: [Int] = []
    public var armsJewels: [Int] = []
    public var waistJewels: [Int] = []
    public var legsJewels: [Int] = []
    public var talismanJewels: [Int] = []

    public init() {}

    /// Parses the exe's 31-integer comma-separated Set Code format.
    init?(setCode: String) {
        let cleaned = setCode
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleaned.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count >= 31 else { return nil }

        var nums: [Int] = []
        nums.reserveCapacity(31)
        for part in parts.prefix(31) {
            guard let value = Int(part) else { return nil }
            nums.append(value)
        }

        func jewelsSlice(_ start: Int) -> [Int] {
            (start..<(start + 3)).map { nums[$0] }.filter { $0 > 0 }
        }

        guard (0...3).contains(nums[0]) else { return nil }
        weaponSlots = nums[0]
        weaponJewels = jewelsSlice(1)

        headID = nums[4] > 0 ? nums[4] : nil
        headJewels = jewelsSlice(5)
        chestID = nums[8] > 0 ? nums[8] : nil
        chestJewels = jewelsSlice(9)
        armsID = nums[12] > 0 ? nums[12] : nil
        armsJewels = jewelsSlice(13)
        waistID = nums[16] > 0 ? nums[16] : nil
        waistJewels = jewelsSlice(17)
        legsID = nums[20] > 0 ? nums[20] : nil
        legsJewels = jewelsSlice(21)

        let tSkill1ID = nums[24]
        let tSkill1Pt = nums[25]
        let tSkill2ID = nums[26]
        let tSkill2Pt = nums[27]
        let tJewels = jewelsSlice(28)
        guard (-14...14).contains(tSkill1Pt), (-14...14).contains(tSkill2Pt) else { return nil }

        if tSkill1ID > 0 || tSkill2ID > 0 || !tJewels.isEmpty {
            let inferredSlots = min(max(tJewels.count, 0), 3)
            let tree1ID = tSkill1ID > 0 ? tSkill1ID : tSkill2ID
            let tree1Pt = tSkill1ID > 0 ? tSkill1Pt : tSkill2Pt
            let tree2ID: Int? = (tSkill1ID > 0 && tSkill2ID > 0 && tSkill2ID != tSkill1ID) ? tSkill2ID : nil
            let tree2Pt = tree2ID == nil ? 0 : tSkill2Pt
            talisman = MHTalisman(
                rarity: 10,
                slots: inferredSlots,
                skillTree1ID: tree1ID,
                skillTree1Points: tree1Pt,
                skillTree2ID: tree2ID,
                skillTree2Points: tree2Pt
            )
            talismanJewels = tJewels
        } else {
            talisman = nil
            talismanJewels = []
        }
    }

    public func armorID(for part: ArmorPart) -> Int? {
        switch part {
        case .head: headID
        case .chest: chestID
        case .arms: armsID
        case .waist: waistID
        case .legs: legsID
        }
    }

    public mutating func setArmorID(_ id: Int?, for part: ArmorPart) {
        switch part {
        case .head: headID = id
        case .chest: chestID = id
        case .arms: armsID = id
        case .waist: waistID = id
        case .legs: legsID = id
        }
    }

    public func jewels(for slot: MHEquipmentSlot) -> [Int] {
        switch slot {
        case .weapon: weaponJewels
        case .head: headJewels
        case .chest: chestJewels
        case .arms: armsJewels
        case .waist: waistJewels
        case .legs: legsJewels
        case .talisman: talismanJewels
        }
    }

    public mutating func setJewels(_ ids: [Int], for slot: MHEquipmentSlot) {
        let clamped = Array(ids.prefix(3))
        switch slot {
        case .weapon: weaponJewels = clamped
        case .head: headJewels = clamped
        case .chest: chestJewels = clamped
        case .arms: armsJewels = clamped
        case .waist: waistJewels = clamped
        case .legs: legsJewels = clamped
        case .talisman: talismanJewels = clamped
        }
    }

    // MARK: - Ping's Dex Set Code (31 comma-separated integers)

    /// Exports the set in the exe's 31-integer comma-separated Set Code format.
    public func exportSetCode() -> String {
        func paddedJewels(_ ids: [Int]) -> [Int] {
            let trimmed = ids.prefix(3)
            return Array(trimmed) + Array(repeating: 0, count: 3 - trimmed.count)
        }

        var values: [Int] = []
        values.append(min(max(weaponSlots, 0), 3))
        values.append(contentsOf: paddedJewels(weaponJewels))

        for part in ArmorPart.allCases {
            values.append(armorID(for: part) ?? 0)
            values.append(contentsOf: paddedJewels(jewels(for: MHEquipmentSlot(rawValue: part.rawValue)!)))
        }

        if let talisman {
            values.append(talisman.skillTree1ID > 0 ? talisman.skillTree1ID : -1)
            values.append(talisman.skillTree1ID > 0 ? talisman.skillTree1Points : 0)
            values.append(talisman.skillTree2ID ?? -1)
            values.append(talisman.skillTree2ID != nil ? talisman.skillTree2Points : 0)
        } else {
            values.append(contentsOf: [-1, 0, -1, 0])
        }
        values.append(contentsOf: paddedJewels(talismanJewels))
        return values.map(String.init).joined(separator: ",")
    }
}
