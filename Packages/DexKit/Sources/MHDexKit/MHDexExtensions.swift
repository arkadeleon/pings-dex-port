//
//  MHDexExtensions.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/10.
//

import AppKit
import DexAppKit

/// Monster Hunter equipment screenshot strip (alias of `DetailPicturesView`).
public typealias EquipmentPicturesView = DetailPicturesView

public extension BadgeView {
    /// "Rare 5", in the game data's own word for rarity.
    nonisolated static func rarity(_ rarity: Int) -> String {
        "\(String(localized: "Rare", table: "Dex")) \(rarity)"
    }
}

public extension TableCell {
    /// A sharpness gauge, or nothing for a weapon without one, drawn `maximumLength` units long.
    static func sharpness(_ sharpness: Sharpness?, maximumLength: Int = SharpnessView.defaultMaximumLength) -> TableCell {
        .custom(text: sharpness.map(SharpnessView.description(of:)) ?? "") { tableView in
            let cell = tableView.makeView(withIdentifier: SharpnessCellView.identifier, owner: nil) as? SharpnessCellView ?? SharpnessCellView()
            cell.sharpnessView.maximumLength = maximumLength
            cell.sharpnessView.sharpness = sharpness
            return cell
        }
    }
}

public extension DetailStatView {
    /// A melee or Palico sharpness gauge stat.
    nonisolated static func sharpness(_ sharpness: Sharpness, maximumLength: Int) -> DetailStatView {
        .custom { _ in
            let view = SharpnessView()
            view.maximumLength = maximumLength
            view.sharpness = sharpness
            return view
        }
    }

    /// Five elemental resistances shaded for hunter or Palico armor.
    nonisolated static func resistances(_ resistances: [Int], isPalico: Bool) -> DetailStatView {
        .custom { _ in
            ResistanceShade.row(resistances, style: isPalico ? ResistanceShade.palicoStyle(for:) : ResistanceShade.style(for:))
        }
    }
}
