//
//  DexAboutPanel.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit

/// Structured credits shown in the standard macOS About panel.
public struct DexAboutInfo: Sendable {
    public struct CreditEntry: Sendable {
        public let name: String
        public let role: String?
        public let url: URL?

        public init(name: String, role: String? = nil, url: String? = nil) {
            self.name = name
            self.role = role
            self.url = url.flatMap(URL.init(string:))
        }
    }

    public struct CreditSection: Sendable {
        public let title: String
        public let entries: [CreditEntry]

        public init(title: String, entries: [CreditEntry]) {
            self.title = title
            self.entries = entries
        }
    }

    public struct License: Sendable {
        public let prefix: String
        public let name: String
        public let url: URL?

        public static var ccByNcNd4: License {
            License(
                prefix: String(localized: "The original Dex is licensed under ", bundle: .module),
                name: "CC BY-NC-ND 4.0",
                url: "http://creativecommons.org/licenses/by-nc-nd/4.0/"
            )
        }

        public init(prefix: String, name: String, url: String? = nil) {
            self.prefix = prefix
            self.name = name
            self.url = url.flatMap(URL.init(string:))
        }
    }

    public let headline: String
    public let homepageURL: URL?
    public let sections: [CreditSection]
    public let copyrightHeading: String
    public let copyrightText: String
    public let license: License?

    public init(
        headline: String,
        homepageURL: String? = "https://sites.google.com/site/pingsdex/",
        sections: [CreditSection] = [],
        copyrightHeading: String,
        copyrightText: String,
        license: License? = .ccByNcNd4
    ) {
        self.headline = headline
        self.homepageURL = homepageURL.flatMap(URL.init(string:))
        self.sections = sections
        self.copyrightHeading = copyrightHeading
        self.copyrightText = copyrightText
        self.license = license
    }
}

/// Renders `DexAboutInfo` into the standard macOS About panel.
@MainActor
public enum DexAboutPanel {
    public static func show(_ info: DexAboutInfo) {
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits(for: info)])
    }

    private static func credits(for info: DexAboutInfo) -> NSAttributedString {
        let text = NSMutableAttributedString()
        let body = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let heading = NSFont.boldSystemFont(ofSize: NSFont.smallSystemFontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        func append(_ string: String, font: NSFont = body, url: URL? = nil) {
            var attributes: [NSAttributedString.Key : Any] = [
                .font: font,
                .paragraphStyle: paragraph,
                .foregroundColor: NSColor.labelColor,
            ]
            if let url {
                attributes[.link] = url
            }
            text.append(NSAttributedString(string: string, attributes: attributes))
        }

        append(info.headline + "\n", url: info.homepageURL)
        append("\n")

        for section in info.sections {
            append(section.title + "\n", font: heading)
            for entry in section.entries {
                append(entry.name, url: entry.url)
                append((entry.role.map { " (\($0))" } ?? "") + "\n")
            }
            append("\n")
        }

        append(info.copyrightHeading + "\n", font: heading)
        append(info.copyrightText)

        if let license = info.license {
            append("\n\n")
            append(license.prefix)
            append(license.name, url: license.url)
            append(".")
        }

        return text
    }
}
