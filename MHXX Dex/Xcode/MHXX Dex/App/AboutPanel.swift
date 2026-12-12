//
//  AboutPanel.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit

/// The standard About panel with form `f`'s credits: the original Dex, its localization
/// helpers and special thanks, Capcom's copyright and the original's license.
@MainActor
enum AboutPanel {
    static func show() {
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    /// Form `f`'s people and links. Special thanks without a link are the ones whose picture
    /// box can't be matched to a name with certainty.
    private static var credits: NSAttributedString {
        let text = NSMutableAttributedString()
        let body = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let heading = NSFont.boldSystemFont(ofSize: NSFont.smallSystemFontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        func append(_ string: String, font: NSFont = body, link: String? = nil) {
            var attributes: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: paragraph, .foregroundColor: NSColor.labelColor]
            if let link, let url = URL(string: link) {
                attributes[.link] = url
            }
            text.append(NSAttributedString(string: string, attributes: attributes))
        }
        func section(_ title: String, _ people: [(name: String, role: String?, link: String?)]) {
            append(title + "\n", font: heading)
            for person in people {
                append(person.name, link: person.link)
                append((person.role.map { " (\($0))" } ?? "") + "\n")
            }
            append("\n")
        }

        append(String(localized: "A Mac port of Ping’s Dex for MHXX") + "\n", link: "https://sites.google.com/site/pingsdex/")
        append("\n")
        section(String(localized: "Localization", table: "Dex"), [
            ("MHVuze", nil, "https://youtube.com/mhvuze"),
            ("flashkiller", nil, "http://blog.naver.com/flashkiller"),
            ("GiulioSKNVitali", nil, "http://sknotes.com"),
            ("Ka_Kui", nil, "https://youtube.com/monhanchile/"),
            ("Bllob", nil, "http://fr.mogapedia.wikia.com/wiki/Utilisateur:Bllob"),
        ])
        section(String(localized: "SpThanks", table: "Dex"), [
            ("MHVuze", "In-game data support, Armor screenshots", "https://youtube.com/mhvuze"),
            ("breakds", "Armor Set Finder, Tech support", "https://github.com/breakds"),
            ("掌机迷", "Sharpness, Screenshot support", "http://weibo.com/npgm"),
            ("People helping other Dex(s)", "Thank you for helping the Dex series", nil),
            ("dasding and team", "Unofficial English translation", nil),
            ("ACG汉化组", "Unofficial Chinese translation", "http://weibo.com/acghh"),
            ("Shan", "Web version developer", nil),
            ("svanheulen", "DLC data decryption", "https://github.com/svanheulen"),
            ("Zeff and team", "Unofficial Spanish translation", nil),
            ("팀 갈무리", "Unofficial Korean translation", nil),
        ])
        append(String(localized: "Copyright", table: "Dex") + "\n", font: heading)
        append("Copyright © 2015-2018 CAPCOM CO., LTD.\nAll Rights Reserved.\n\n")
        append(String(localized: "The original Dex is licensed under ") )
        append("CC BY-NC-ND 4.0", link: "http://creativecommons.org/licenses/by-nc-nd/4.0/")
        append(".")
        return text
    }
}
