//
//  AboutPanel.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit

/// The standard About panel crediting the original Ping's MHRS Dex and Capcom.
@MainActor
enum AboutPanel {
    static func show() {
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    private static var credits: NSAttributedString {
        let text = NSMutableAttributedString()
        let body = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let heading = NSFont.boldSystemFont(ofSize: NSFont.smallSystemFontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        func append(_ string: String, font: NSFont = body, link: String? = nil) {
            var attributes: [NSAttributedString.Key : Any] = [
                .font: font,
                .paragraphStyle: paragraph,
                .foregroundColor: NSColor.labelColor,
            ]
            if let link, let url = URL(string: link) {
                attributes[.link] = url
            }
            text.append(NSAttributedString(string: string, attributes: attributes))
        }

        append(String(localized: "A Mac port of Ping’s Dex for MHRS") + "\n", link: "https://sites.google.com/site/pingsdex/")
        append("\n")
        append(String(localized: "Copyright", table: "Dex") + "\n", font: heading)
        append("Copyright © 2021-2023 CAPCOM CO., LTD.\nAll Rights Reserved.\n\n")
        append(String(localized: "The original Dex is licensed under "))
        append("CC BY-NC-ND 4.0", link: "http://creativecommons.org/licenses/by-nc-nd/4.0/")
        append(".")
        return text
    }
}
