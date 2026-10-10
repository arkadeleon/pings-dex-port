//
//  SharpnessBar.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// A melee weapon's sharpness gauge: seven colored segments from red to purple.
///
/// `segments` are the lengths of red, orange, yellow, green, blue, white and purple, in game units.
/// Decoding them from `DB_Wpn.Sharp` belongs to the weapon detail screen.
struct SharpnessBar: View {
    let segments: [Int]

    /// The full gauge length; segments are drawn relative to it so different weapons line up.
    var maximum = 400

    /// Segment colors, taken from the Windows app.
    static let colors: [Color] = [
        Color(red: 255 / 255, green: 0 / 255, blue: 0 / 255),
        Color(red: 255 / 255, green: 146 / 255, blue: 0 / 255),
        Color(red: 255 / 255, green: 255 / 255, blue: 0 / 255),
        Color(red: 0 / 255, green: 211 / 255, blue: 0 / 255),
        Color(red: 0 / 255, green: 0 / 255, blue: 255 / 255),
        Color(red: 255 / 255, green: 255 / 255, blue: 255 / 255),
        Color(red: 99 / 255, green: 0 / 255, blue: 255 / 255),
    ]

    /// The gauge background (`76, 76, 76` in the Windows app).
    static let background = Color(red: 76 / 255, green: 76 / 255, blue: 76 / 255)

    var body: some View {
        GeometryReader { proxy in
            let scale = proxy.size.width / CGFloat(max(maximum, segments.reduce(0, +), 1))
            HStack(spacing: 0) {
                ForEach(Array(segments.prefix(Self.colors.count).enumerated()), id: \.offset) { index, length in
                    Self.colors[index]
                        .frame(width: CGFloat(max(length, 0)) * scale)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 8)
        .padding(2)
        .background(Self.background)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Sharpness", tableName: "Dex"))
        .accessibilityValue(Text(verbatim: segments.map(String.init).joined(separator: ", ")))
    }
}

#Preview {
    VStack(spacing: 12) {
        SharpnessBar(segments: [50, 50, 50, 50, 50, 50, 20])
        SharpnessBar(segments: [100, 50, 50, 60, 40, 0, 0])
    }
    .padding()
}
