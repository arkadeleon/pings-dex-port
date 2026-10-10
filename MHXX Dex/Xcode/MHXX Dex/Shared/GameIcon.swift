//
//  GameIcon.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// A pixel-art icon from `GameImages.xcassets`, scaled without smoothing.
///
/// The extracted icons are 16 × 16 bitmaps; nearest-neighbor scaling keeps them crisp.
struct GameIcon: View {
    let name: String
    var size: CGFloat

    init(_ name: String, size: CGFloat = 20) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image(name)
            .resizable()
            .interpolation(.none)
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        GameIcon("Itm_0001")
        GameIcon("Wpn_0101", size: 32)
        GameIcon("Module_Mon", size: 48)
    }
    .padding()
}
